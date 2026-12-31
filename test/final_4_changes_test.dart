import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/core/platform/ios_stub_vyra_platform_bridge.dart';
import 'package:vyra/data/db/vyra_database.dart';
import 'package:vyra/data/settings/vyra_settings_repository.dart';
import 'package:vyra/features/library/library_screen.dart';
import 'package:vyra/features/media_photos/custom_photo_picker_sheet.dart';
import 'package:vyra/features/media_photos/online_photo_search_service.dart';
import 'package:vyra/providers/vyra_providers.dart';
import 'package:vyra/providers/vyra_ui_providers.dart';
import 'package:vyra/ui/theme/vyra_theme.dart';

class _EmptyPlaylistsNotifier extends PlaylistsNotifier {
  @override
  List<Playlist> build() => const [];
}

class _NoOpDb extends Fake implements VyraDatabase {}

class _NoOpFavorites extends FavoritesNotifier {
  @override
  Set<String> build() => const {};
}

class _NoOpRecentIds extends RecentPlaysNotifier {
  @override
  List<String> build() => const [];
}

class _NoOpLibrary extends LibraryNotifier {
  @override
  LibraryState build() => const LibraryState(songs: [], hasPermission: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('OnlinePhotoSearchService unit tests', () {
    test('upgrades iTunes artwork URLs to 600x600bb', () {
      expect(
        OnlinePhotoSearchService.upgradeItunesArtworkUrl(
          'https://is1-ssl.mzstatic.com/image/thumb/abc/100x100bb.jpg',
        ),
        'https://is1-ssl.mzstatic.com/image/thumb/abc/600x600bb.jpg',
      );
      expect(
        OnlinePhotoSearchService.upgradeItunesArtworkUrl(
          'https://example.com/60x60bb.png',
        ),
        'https://example.com/600x600bb.png',
      );
    });

    test('parses Deezer artists JSON and skips blank silhouette placeholders', () {
      final body = jsonEncode({
        'data': [
          {
            'id': 1,
            'name': 'Real Artist',
            'picture_big': 'https://e-cdns-images.dzcdn.net/images/artist/abc/500x500.jpg',
            'picture_xl': 'https://e-cdns-images.dzcdn.net/images/artist/abc/1000x1000.jpg',
          },
          {
            'id': 2,
            'name': 'Blank Silhouette',
            'picture_big': 'https://e-cdns-images.dzcdn.net/images/artist//500x500.jpg',
          },
          {
            'id': 3,
            'name': 'Empty Hash',
            'picture_xl': 'https://cdn-images.dzcdn.net/images/artist/d41d8cd98f00b204e9800998ecf8427e/1000x1000.jpg',
          },
        ],
      });
      final parsed = OnlinePhotoSearchService.parseDeezerArtistsJson(body);
      expect(parsed.length, 1);
      expect(parsed.first.title, 'Real Artist');
      expect(parsed.first.fullUrl, contains('1000x1000.jpg'));
    });

    test('parses iTunes album JSON with upgraded 600x600bb cover URLs', () {
      final body = jsonEncode({
        'results': [
          {
            'collectionId': 99,
            'collectionName': 'Afterglow',
            'artistName': 'Nova',
            'artworkUrl100': 'https://is1-ssl.mzstatic.com/image/thumb/x/100x100bb.jpg',
          },
        ],
      });
      final parsed = OnlinePhotoSearchService.parseItunesAlbumsJson(body);
      expect(parsed.length, 1);
      expect(parsed.first.title, 'Afterglow');
      expect(parsed.first.fullUrl, endsWith('600x600bb.jpg'));
    });

    test('downloads validated image bytes into isolated custom folders (never artwork_cache_v2)', () async {
      // Minimal valid JPEG header + padding
      final fakeJpeg = Uint8List.fromList([
        0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x02, 0x03,
      ]);
      final client = MockClient((req) async => http.Response.bytes(fakeJpeg, 200));
      final service = OnlinePhotoSearchService(client: client);
      final tmp = await Directory.systemTemp.createTemp('vyra_photo_test_');
      addTearDown(() => tmp.delete(recursive: true));

      final savedArtist = await service.downloadAndSave(
        kind: OnlinePhotoTargetKind.artist,
        entityKey: 'Arijit Singh',
        imageUrl: 'https://example.com/a.jpg',
        baseDirOverride: tmp,
      );
      expect(savedArtist, contains('custom_artist_photos'));
      expect(savedArtist, isNot(contains('artwork_cache_v2')));
      expect(File(savedArtist).existsSync(), isTrue);

      final savedAlbum = await service.downloadAndSave(
        kind: OnlinePhotoTargetKind.album,
        entityKey: 'alb_42',
        imageUrl: 'https://example.com/b.jpg',
        baseDirOverride: tmp,
      );
      expect(savedAlbum, contains('custom_album_photos'));
      expect(savedAlbum, isNot(contains('artwork_cache_v2')));
      expect(File(savedAlbum).existsSync(), isTrue);
    });

    test('rejects invalid non-image bytes safely', () async {
      final notImage = Uint8List.fromList(utf8.encode('<html>not an image</html>'));
      final client = MockClient((_) async => http.Response.bytes(notImage, 200));
      final service = OnlinePhotoSearchService(client: client);
      final tmp = await Directory.systemTemp.createTemp('vyra_photo_bad_');
      addTearDown(() => tmp.delete(recursive: true));

      await expectLater(
        service.downloadAndSave(
          kind: OnlinePhotoTargetKind.album,
          entityKey: 'bad',
          imageUrl: 'https://example.com/bad.jpg',
          baseDirOverride: tmp,
        ),
        throwsFormatException,
      );
    });
  });

  group('LibraryScreen single playlist button & Custom Photo Sheet UI', () {
    testWidgets('LibraryScreen empty state shows calm text and strictly ONE + New button', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = VyraSettingsRepository(prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vyraSettingsRepoProvider.overrideWithValue(repo),
            vyraDatabaseProvider.overrideWithValue(_NoOpDb()),
            vyraPlatformBridgeProvider.overrideWithValue(const StubVyraPlatformBridge()),
            libraryProvider.overrideWith(_NoOpLibrary.new),
            favoriteIdsProvider.overrideWith(_NoOpFavorites.new),
            recentSongIdsProvider.overrideWith(_NoOpRecentIds.new),
            playlistsProvider.overrideWith(_EmptyPlaylistsNotifier.new),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.dark),
            home: Scaffold(
              body: LibraryScreen(
                scrollToTopTrigger: 0,
                onScrolledChanged: (_) {},
                onCompactChanged: (_) {},
                onOpenAlbum: (_) {},
                onOpenArtist: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('lib_pl_new_btn')), findsOneWidget);
      expect(find.text('No playlists yet'), findsOneWidget);
      expect(find.text('Create your first playlist'), findsNothing);
      expect(find.text('Create playlist'), findsNothing);
      expect(find.byKey(const ValueKey('lib_pl_create_slot')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Online photo search sheet shows Retry on error and dark-safe transparent input', (tester) async {
      final failingClient = MockClient((_) async => throw const SocketException('offline'));
      final service = OnlinePhotoSearchService(client: failingClient);

      await tester.pumpWidget(
        MaterialApp(
          theme: VyraTheme.buildTheme(brightness: Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showVyraOnlinePhotoSearchSheet(
                    context: ctx,
                    kind: OnlinePhotoTargetKind.artist,
                    entityKey: 'nova',
                    initialQuery: 'Nova',
                    searchService: service,
                    onPhotoSaved: (_) async {},
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byKey(const ValueKey('online_photo_search_input')), findsOneWidget);
      final tf = tester.widget<TextField>(find.byKey(const ValueKey('online_photo_search_input')));
      expect(tf.decoration?.filled, isFalse);
      expect(tf.decoration?.fillColor, Colors.transparent);
      expect(find.byKey(const ValueKey('online_photo_retry_btn')), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
