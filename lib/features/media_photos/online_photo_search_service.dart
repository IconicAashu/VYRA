import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum OnlinePhotoTargetKind { artist, album }

@immutable
class OnlinePhotoResult {
  const OnlinePhotoResult({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.thumbUrl,
    required this.fullUrl,
    required this.source,
  });

  final String id;
  final String title;
  final String subtitle;
  final String thumbUrl;
  final String fullUrl;
  final String source;
}

/// Pure on-demand web image search & isolated local storage for custom Artist
/// portraits and Album covers.
///
/// Guarantees:
/// - Zero API keys, zero background calls, zero ads.
/// - `10s` HTTP timeout, `User-Agent`, `5 MB` download cap, magic-byte validation.
/// - Saves strictly into isolated `custom_artist_photos/` or `custom_album_photos/`
///   folders — NEVER touches `artwork_cache_v2/` per-song embedded covers!
class OnlinePhotoSearchService {
  OnlinePhotoSearchService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  static const Duration requestTimeout = Duration(seconds: 10);
  static const int maxDownloadBytes = 5 * 1024 * 1024;
  static const Map<String, String> _headers = {
    'User-Agent': 'VYRA/5.1.0 (Android Music Player)',
    'Accept': 'application/json',
  };

  /// Upgrades an iTunes artwork URL (e.g. `100x100bb.jpg`) to crisp `600x600bb`.
  static String upgradeItunesArtworkUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.replaceAllMapped(
      RegExp(r'(\d+)x(\d+)bb'),
      (_) => '600x600bb',
    );
  }

  /// Parses Deezer `/search/artist` JSON, skipping blank default silhouettes.
  static List<OnlinePhotoResult> parseDeezerArtistsJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) return const [];
      final data = decoded['data'];
      if (data is! List) return const [];
      final results = <OnlinePhotoResult>[];
      final seen = <String>{};
      for (final item in data) {
        if (item is! Map) continue;
        final rawBig = (item['picture_big'] as String?)?.trim() ?? '';
        final rawXl = (item['picture_xl'] as String?)?.trim() ?? '';
        final rawMed = (item['picture_medium'] as String?)?.trim() ?? '';
        final bestFull = rawXl.isNotEmpty ? rawXl : (rawBig.isNotEmpty ? rawBig : rawMed);
        final bestThumb = rawBig.isNotEmpty ? rawBig : (rawMed.isNotEmpty ? rawMed : rawXl);
        if (!_isValidArtistImageUrl(bestFull)) continue;
        if (!seen.add(bestFull)) continue;
        results.add(
          OnlinePhotoResult(
            id: 'dz_ar_${item['id'] ?? results.length}',
            title: (item['name'] as String?)?.trim() ?? 'Artist',
            subtitle: 'Deezer Artist',
            thumbUrl: bestThumb,
            fullUrl: bestFull,
            source: 'deezer',
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  /// Parses Deezer `/search/album` JSON.
  static List<OnlinePhotoResult> parseDeezerAlbumsJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) return const [];
      final data = decoded['data'];
      if (data is! List) return const [];
      final results = <OnlinePhotoResult>[];
      final seen = <String>{};
      for (final item in data) {
        if (item is! Map) continue;
        final rawBig = (item['cover_big'] as String?)?.trim() ?? '';
        final rawXl = (item['cover_xl'] as String?)?.trim() ?? '';
        final rawMed = (item['cover_medium'] as String?)?.trim() ?? '';
        final bestFull = rawXl.isNotEmpty ? rawXl : (rawBig.isNotEmpty ? rawBig : rawMed);
        final bestThumb = rawBig.isNotEmpty ? rawBig : (rawMed.isNotEmpty ? rawMed : rawXl);
        if (bestFull.isEmpty || !bestFull.startsWith('http')) continue;
        if (!seen.add(bestFull)) continue;
        final artistObj = item['artist'];
        final artistName =
            artistObj is Map ? ((artistObj['name'] as String?)?.trim() ?? '') : '';
        results.add(
          OnlinePhotoResult(
            id: 'dz_al_${item['id'] ?? results.length}',
            title: (item['title'] as String?)?.trim() ?? 'Album',
            subtitle: artistName.isNotEmpty ? artistName : 'Deezer',
            thumbUrl: bestThumb,
            fullUrl: bestFull,
            source: 'deezer',
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  /// Parses iTunes `/search?entity=album` JSON and upgrades artwork to `600x600bb`.
  static List<OnlinePhotoResult> parseItunesAlbumsJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) return const [];
      final items = decoded['results'];
      if (items is! List) return const [];
      final results = <OnlinePhotoResult>[];
      final seen = <String>{};
      for (final item in items) {
        if (item is! Map) continue;
        final raw = (item['artworkUrl100'] as String?)?.trim() ??
            (item['artworkUrl60'] as String?)?.trim() ??
            '';
        final upgraded = upgradeItunesArtworkUrl(raw);
        if (upgraded.isEmpty || !upgraded.startsWith('http')) continue;
        if (!seen.add(upgraded)) continue;
        results.add(
          OnlinePhotoResult(
            id: 'it_${item['collectionId'] ?? results.length}',
            title: (item['collectionName'] as String?)?.trim() ?? 'Album',
            subtitle: (item['artistName'] as String?)?.trim() ?? 'iTunes',
            thumbUrl: upgraded,
            fullUrl: upgraded,
            source: 'itunes',
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  static bool _isValidArtistImageUrl(String url) {
    if (url.isEmpty || !url.startsWith('http')) return false;
    // Skip Deezer blank/default placeholder silhouette hashes
    if (url.contains('/images/artist//')) return false;
    if (url.contains('d41d8cd98f00b204e9800998ecf8427e')) return false;
    return true;
  }

  /// Detects file extension from image magic bytes (`jpg` / `png` / `webp` / `gif`).
  static String? detectImageExtension(Uint8List bytes) {
    if (bytes.length < 12) return null;
    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return 'jpg';
    // PNG: 89 50 4E 47
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    // WEBP: RIFF....WEBP
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    // GIF: GIF8
    if (bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38) {
      return 'gif';
    }
    return null;
  }

  Future<List<OnlinePhotoResult>> search({
    required OnlinePhotoTargetKind kind,
    required String query,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final encoded = Uri.encodeQueryComponent(trimmed);

    Object? firstError;

    if (kind == OnlinePhotoTargetKind.artist) {
      try {
        final uri = Uri.parse(
          'https://api.deezer.com/search/artist?q=$encoded&limit=24',
        );
        final res =
            await _client.get(uri, headers: _headers).timeout(requestTimeout);
        if (res.statusCode == 200) {
          final parsed = parseDeezerArtistsJson(res.body);
          if (parsed.isNotEmpty) return parsed;
        }
      } catch (e) {
        firstError = e;
      }
      // Graceful fallback to iTunes album artwork for artist portraits
      final itunesUri = Uri.parse(
        'https://itunes.apple.com/search?term=$encoded&entity=album&limit=24',
      );
      final res = await _client
          .get(itunesUri, headers: _headers)
          .timeout(requestTimeout);
      if (res.statusCode == 200) {
        final parsed = parseItunesAlbumsJson(res.body);
        if (parsed.isNotEmpty) return parsed;
      } else if (firstError != null) {
        throw firstError;
      }
      return const [];
    } else {
      try {
        final itunesUri = Uri.parse(
          'https://itunes.apple.com/search?term=$encoded&entity=album&limit=24',
        );
        final res = await _client
            .get(itunesUri, headers: _headers)
            .timeout(requestTimeout);
        if (res.statusCode == 200) {
          final parsed = parseItunesAlbumsJson(res.body);
          if (parsed.isNotEmpty) return parsed;
        }
      } catch (e) {
        firstError = e;
      }
      // Graceful fallback to Deezer album search
      final dzUri = Uri.parse(
        'https://api.deezer.com/search/album?q=$encoded&limit=24',
      );
      final res =
          await _client.get(dzUri, headers: _headers).timeout(requestTimeout);
      if (res.statusCode == 200) {
        final parsed = parseDeezerAlbumsJson(res.body);
        if (parsed.isNotEmpty) return parsed;
      } else if (firstError != null) {
        throw firstError;
      }
      return const [];
    }
  }

  /// Downloads image bytes safely (`<= 5 MB`, magic-byte validated) and writes
  /// to an isolated custom photo folder (`custom_artist_photos/` or `custom_album_photos/`).
  Future<String> downloadAndSave({
    required OnlinePhotoTargetKind kind,
    required String entityKey,
    required String imageUrl,
    Directory? baseDirOverride,
  }) async {
    final uri = Uri.parse(imageUrl);
    final res = await _client
        .get(uri, headers: const {'User-Agent': 'VYRA/5.1.0'})
        .timeout(requestTimeout);
    if (res.statusCode != 200) {
      throw HttpException('Download failed (HTTP ${res.statusCode})');
    }
    final bytes = res.bodyBytes;
    if (bytes.isEmpty || bytes.length > maxDownloadBytes) {
      throw const FormatException('Invalid or oversized image.');
    }
    final ext = detectImageExtension(bytes);
    if (ext == null) {
      throw const FormatException('Unsupported image format.');
    }

    final folderName = kind == OnlinePhotoTargetKind.artist
        ? 'custom_artist_photos'
        : 'custom_album_photos';
    final rootDir = baseDirOverride ?? await getApplicationSupportDirectory();
    final targetDir = Directory(p.join(rootDir.path, folderName));
    if (!targetDir.existsSync()) {
      await targetDir.create(recursive: true);
    }

    final safeId = entityKey
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9._-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final outFile = File(p.join(targetDir.path, '${safeId}_$stamp.$ext'));
    await outFile.writeAsBytes(bytes, flush: true);
    return outFile.path;
  }
}
