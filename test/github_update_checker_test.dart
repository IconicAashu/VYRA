import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vyra/features/settings/vyra_developer_info.dart';
import 'package:vyra/features/update/github_update_checker.dart';

void main() {
  group('GithubUpdateChecker', () {
    test('targets public IconicAashu/VYRA endpoints and sends required User-Agent header', () async {
      http.Request? captured;
      final client = MockClient((req) async {
        captured = req;
        return http.Response(
          jsonEncode({'tag_name': 'v5.1.0', 'assets': []}),
          200,
        );
      });
      final checker = GithubUpdateChecker(client: client);
      final res = await checker.checkLatest(currentVersion: '5.1.0');

      expect(
        captured?.url.toString(),
        'https://api.github.com/repos/IconicAashu/VYRA/releases/latest',
      );
      expect(captured?.headers['Accept'], 'application/vnd.github+json');
      expect(captured?.headers['User-Agent'], 'VYRA-App/5.1.0');
      expect(res.status, GithubUpdateStatus.upToDate);
      expect(res.message, "You're on the latest version (v5.1.0)");
    });

    test('normalizes leading v, build metadata, and prerelease suffixes accurately', () {
      expect(GithubUpdateChecker.normalizeVersion('v5.1.0+19'), '5.1.0');
      expect(GithubUpdateChecker.normalizeVersion('V5.2.0-rc.1'), '5.2.0');
      expect(GithubUpdateChecker.isNewerVersion('v5.2.0', '5.1.0+19'), isTrue);
      expect(GithubUpdateChecker.isNewerVersion('5.1.1', 'v5.1.0'), isTrue);
      expect(GithubUpdateChecker.isNewerVersion('v5.1.0', '5.1.0'), isFalse);
      expect(GithubUpdateChecker.isNewerVersion('v5.0.9', '5.1.0'), isFalse);
      expect(GithubUpdateChecker.isNewerVersion('v6.0.0-beta.1', '5.9.9'), isTrue);
    });

    test('returns updateAvailable and picks arm64 or universal APK cleanly', () async {
      final body = jsonEncode({
        'tag_name': 'v5.2.0',
        'draft': false,
        'prerelease': false,
        'body': '## Highlights\n- New audio enhancements',
        'html_url': 'https://github.com/IconicAashu/VYRA/releases/tag/v5.2.0',
        'published_at': '2027-01-05T10:00:00Z',
        'assets': [
          {
            'name': 'VYRA-v5.2.0.apk',
            'size': 62000000,
            'browser_download_url':
                'https://github.com/IconicAashu/VYRA/releases/download/v5.2.0/VYRA-v5.2.0.apk',
          },
          {
            'name': 'VYRA-v5.2.0-arm64.apk',
            'size': 25000000,
            'browser_download_url':
                'https://github.com/IconicAashu/VYRA/releases/download/v5.2.0/VYRA-v5.2.0-arm64.apk',
          },
        ],
      });
      final client = MockClient((_) async => http.Response(body, 200));
      final checker = GithubUpdateChecker(client: client);

      final armRes = await checker.checkLatest(
        currentVersion: '5.1.0',
        preferArm64: true,
      );
      expect(armRes.status, GithubUpdateStatus.updateAvailable);
      expect(armRes.version, '5.2.0');
      expect(armRes.apkAsset?.name, 'VYRA-v5.2.0-arm64.apk');
      expect(armRes.targetUrl, endsWith('VYRA-v5.2.0-arm64.apk'));

      final univRes = await checker.checkLatest(
        currentVersion: '5.1.0',
        preferArm64: false,
      );
      expect(univRes.apkAsset?.name, 'VYRA-v5.2.0.apk');
      expect(univRes.targetUrl, endsWith('VYRA-v5.2.0.apk'));
    });

    test('falls back to release html_url when no APK asset is attached', () async {
      final body = jsonEncode({
        'tag_name': 'v5.2.0',
        'html_url': 'https://github.com/IconicAashu/VYRA/releases/tag/v5.2.0',
        'assets': [
          {'name': 'SHA256SUMS.txt', 'size': 256, 'browser_download_url': 'https://example.com/s'},
        ],
      });
      final checker = GithubUpdateChecker(
        client: MockClient((_) async => http.Response(body, 200)),
      );
      final res = await checker.checkLatest(currentVersion: '5.1.0');
      expect(res.status, GithubUpdateStatus.updateAvailable);
      expect(res.apkAsset, isNull);
      expect(res.targetUrl, 'https://github.com/IconicAashu/VYRA/releases/tag/v5.2.0');
    });

    test('ignores draft and prerelease responses', () async {
      final draftChecker = GithubUpdateChecker(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'tag_name': 'v6.0.0', 'draft': true, 'prerelease': false}),
            200,
          ),
        ),
      );
      expect(
        (await draftChecker.checkLatest(currentVersion: '5.1.0')).status,
        GithubUpdateStatus.upToDate,
      );

      final preChecker = GithubUpdateChecker(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'tag_name': 'v6.0.0', 'draft': false, 'prerelease': true}),
            200,
          ),
        ),
      );
      expect(
        (await preChecker.checkLatest(currentVersion: '5.1.0')).status,
        GithubUpdateStatus.upToDate,
      );
    });

    test('handles 404, 403/429 rate limit, offline, timeout, and malformed JSON cleanly', () async {
      final r404 = await GithubUpdateChecker(
        client: MockClient((_) async => http.Response('Not Found', 404)),
      ).checkLatest(currentVersion: '5.1.0');
      expect(r404.status, GithubUpdateStatus.noReleases);
      expect(r404.message, 'No releases published yet');

      final r403 = await GithubUpdateChecker(
        client: MockClient((_) async => http.Response('rate limit', 403)),
      ).checkLatest(currentVersion: '5.1.0');
      expect(r403.status, GithubUpdateStatus.rateLimited);
      expect(r403.htmlUrl, VyraDeveloperInfo.releasesPageUrl);

      final r429 = await GithubUpdateChecker(
        client: MockClient((_) async => http.Response('too many requests', 429)),
      ).checkLatest(currentVersion: '5.1.0');
      expect(r429.status, GithubUpdateStatus.rateLimited);

      final rOffline = await GithubUpdateChecker(
        client: MockClient((_) async => throw const SocketException('offline')),
      ).checkLatest(currentVersion: '5.1.0');
      expect(rOffline.status, GithubUpdateStatus.offline);

      final rTimeout = await GithubUpdateChecker(
        client: MockClient((_) async => throw TimeoutException('slow')),
      ).checkLatest(currentVersion: '5.1.0');
      expect(rTimeout.status, GithubUpdateStatus.offline);

      final rBadJson = await GithubUpdateChecker(
        client: MockClient((_) async => http.Response('{invalid', 200)),
      ).checkLatest(currentVersion: '5.1.0');
      expect(rBadJson.status, GithubUpdateStatus.error);
    });
  });
}
