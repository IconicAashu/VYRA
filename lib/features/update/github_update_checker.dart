import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../settings/vyra_developer_info.dart';

enum GithubUpdateStatus {
  updateAvailable,
  upToDate,
  noReleases,
  rateLimited,
  offline,
  error,
}

@immutable
class GithubApkAsset {
  const GithubApkAsset({
    required this.name,
    required this.downloadUrl,
    required this.sizeBytes,
  });

  final String name;
  final String downloadUrl;
  final int sizeBytes;
}

@immutable
class GithubUpdateResult {
  const GithubUpdateResult({
    required this.status,
    required this.message,
    this.version = '',
    this.releaseNotes = '',
    this.htmlUrl = VyraDeveloperInfo.releasesPageUrl,
    this.apkAsset,
    this.publishedAt,
  });

  final GithubUpdateStatus status;
  final String message;
  final String version;
  final String releaseNotes;
  final String htmlUrl;
  final GithubApkAsset? apkAsset;
  final String? publishedAt;

  /// Direct APK download URL if matched, falling back to the GitHub release page.
  String get targetUrl => apkAsset?.downloadUrl ?? htmlUrl;
}

/// Hardened GitHub Releases update checker targeting the public repository
/// `https://github.com/IconicAashu/VYRA`.
class GithubUpdateChecker {
  GithubUpdateChecker({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  static const Duration requestTimeout = Duration(seconds: 12);

  static Map<String, String> buildHeaders(String currentVersion) {
    final clean = normalizeVersion(currentVersion);
    return {
      'Accept': 'application/vnd.github+json',
      'User-Agent': 'VYRA-App/${clean.isEmpty ? "5.1.0" : clean}',
    };
  }

  /// Strips leading `v`/`V`, build metadata (`+19`), and prerelease suffixes (`-beta.1`).
  static String normalizeVersion(String raw) {
    var v = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final plusIdx = v.indexOf('+');
    if (plusIdx >= 0) v = v.substring(0, plusIdx);
    final dashIdx = v.indexOf('-');
    if (dashIdx >= 0) v = v.substring(0, dashIdx);
    return v.trim();
  }

  /// Returns `true` strictly when [remote] SemVer is newer than [local].
  static bool isNewerVersion(String remote, String local) {
    final rNorm = normalizeVersion(remote);
    final lNorm = normalizeVersion(local);
    if (rNorm.isEmpty || lNorm.isEmpty) return false;
    final rParts = rNorm.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final lParts = lNorm.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    for (var i = 0; i < 3; i++) {
      final rv = i < rParts.length ? rParts[i] : 0;
      final lv = i < lParts.length ? lParts[i] : 0;
      if (rv > lv) return true;
      if (rv < lv) return false;
    }
    return false;
  }

  /// Selects the best matching APK asset:
  /// - Prefers `*arm64*.apk` when [preferArm64] is `true`.
  /// - Otherwise picks the universal APK (`VYRA-v*.apk` / non-arm64 `.apk`),
  ///   falling back to the first `.apk` asset.
  static GithubApkAsset? pickApkAsset(
    List<dynamic> rawAssets, {
    required bool preferArm64,
  }) {
    final apks = <GithubApkAsset>[];
    for (final item in rawAssets) {
      if (item is! Map) continue;
      final name = (item['name'] as String?)?.trim() ?? '';
      final url = (item['browser_download_url'] as String?)?.trim() ?? '';
      if (name.isEmpty || url.isEmpty) continue;
      if (!name.toLowerCase().endsWith('.apk')) continue;
      final size = (item['size'] as num?)?.toInt() ?? 0;
      apks.add(
        GithubApkAsset(name: name, downloadUrl: url, sizeBytes: size),
      );
    }
    if (apks.isEmpty) return null;

    final arm64 = apks.where((a) {
      final n = a.name.toLowerCase();
      return n.contains('arm64') || n.contains('v8a');
    }).toList();
    final universal = apks.where((a) {
      final n = a.name.toLowerCase();
      return !n.contains('arm64') &&
          !n.contains('armeabi') &&
          !n.contains('x86');
    }).toList();

    if (preferArm64 && arm64.isNotEmpty) return arm64.first;
    if (universal.isNotEmpty) return universal.first;
    return apks.first;
  }

  Future<GithubUpdateResult> checkLatest({
    required String currentVersion,
    bool preferArm64 = true,
  }) async {
    final cleanCurrent = normalizeVersion(currentVersion);
    try {
      final resp = await _client
          .get(
            Uri.parse(VyraDeveloperInfo.latestReleaseApiUrl),
            headers: buildHeaders(cleanCurrent),
          )
          .timeout(requestTimeout);

      if (resp.statusCode == 404) {
        return const GithubUpdateResult(
          status: GithubUpdateStatus.noReleases,
          message: 'No releases published yet',
        );
      }
      if (resp.statusCode == 403 || resp.statusCode == 429) {
        return const GithubUpdateResult(
          status: GithubUpdateStatus.rateLimited,
          message: 'GitHub rate limit reached. Try again shortly.',
        );
      }
      if (resp.statusCode != 200) {
        return GithubUpdateResult(
          status: GithubUpdateStatus.error,
          message: 'Unable to check updates (HTTP ${resp.statusCode})',
        );
      }

      final decoded = jsonDecode(resp.body);
      if (decoded is! Map) {
        return const GithubUpdateResult(
          status: GithubUpdateStatus.error,
          message: 'Unexpected response from GitHub',
        );
      }

      final isDraft = decoded['draft'] == true;
      final isPrerelease = decoded['prerelease'] == true;
      final rawTag = (decoded['tag_name'] as String?) ?? '';
      final normalizedTag = normalizeVersion(rawTag);
      final htmlUrl = ((decoded['html_url'] as String?)?.trim().isNotEmpty ?? false)
          ? (decoded['html_url'] as String).trim()
          : VyraDeveloperInfo.releasesPageUrl;

      // Never prompt users to install drafts or prereleases.
      if (isDraft || isPrerelease || normalizedTag.isEmpty) {
        return GithubUpdateResult(
          status: GithubUpdateStatus.upToDate,
          version: cleanCurrent,
          htmlUrl: htmlUrl,
          message: "You're on the latest version (v$cleanCurrent)",
        );
      }

      final notes = (decoded['body'] as String?) ?? '';
      final publishedAt = decoded['published_at'] as String?;
      final rawAssets = decoded['assets'] is List
          ? decoded['assets'] as List<dynamic>
          : const [];
      final asset = pickApkAsset(rawAssets, preferArm64: preferArm64);

      if (isNewerVersion(normalizedTag, cleanCurrent)) {
        return GithubUpdateResult(
          status: GithubUpdateStatus.updateAvailable,
          version: normalizedTag,
          releaseNotes: notes,
          htmlUrl: htmlUrl,
          apkAsset: asset,
          publishedAt: publishedAt,
          message: 'v$normalizedTag available',
        );
      }

      return GithubUpdateResult(
        status: GithubUpdateStatus.upToDate,
        version: normalizedTag,
        htmlUrl: htmlUrl,
        publishedAt: publishedAt,
        message: "You're on the latest version (v$cleanCurrent)",
      );
    } on TimeoutException {
      return const GithubUpdateResult(
        status: GithubUpdateStatus.offline,
        message: 'Update check timed out. Check your connection.',
      );
    } on SocketException {
      return const GithubUpdateResult(
        status: GithubUpdateStatus.offline,
        message: 'Unable to check for updates (offline)',
      );
    } on FormatException {
      return const GithubUpdateResult(
        status: GithubUpdateStatus.error,
        message: 'Could not read release information',
      );
    } catch (_) {
      return const GithubUpdateResult(
        status: GithubUpdateStatus.offline,
        message: 'Unable to check for updates (offline)',
      );
    }
  }
}
