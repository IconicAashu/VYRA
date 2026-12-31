import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyra/core/models/song.dart';
import 'package:vyra/core/platform/android_vyra_platform_bridge.dart';
import 'package:vyra/features/home_widget/vyra_widget_sync_service.dart';

Song _song({
  required String id,
  required String title,
  required String artist,
  int durationMs = 180000,
  String filePath = '/storage/emulated/0/Music/track.mp3',
}) {
  return Song(
    id: id,
    title: title,
    artist: artist,
    artistId: 'ar_$id',
    album: 'Test Album',
    albumId: 'al_$id',
    durationMs: durationMs,
    sizeBytes: 4096000,
    dateAdded: 1700000000,
    dateModified: 1700000000,
    filePath: filePath,
    contentUri: 'content://media/external/audio/media/$id',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VyraWidgetPayload serialization & isolation', () {
    test('serializes active track metadata, favorite, streak, and quick tracks', () {
      final current = _song(
        id: '101',
        title: 'Starlight Drive',
        artist: 'Nova Pulse',
        durationMs: 215000,
        filePath: '/Music/starlight.mp3',
      );
      final q1 = _song(id: '201', title: 'Midnight Echo', artist: 'Aria', filePath: '/Music/q1.mp3');
      final q2 = _song(id: '202', title: 'Crimson Wave', artist: 'Kairo', filePath: '/Music/q2.mp3');
      final q3 = _song(id: '203', title: 'Glass Horizon', artist: 'Lumen', filePath: '/Music/q3.mp3');
      final q4 = _song(id: '204', title: 'Velvet Sky', artist: 'Sol', filePath: '/Music/q4.mp3');
      final q5 = _song(id: '205', title: 'Extra Song', artist: 'Zed', filePath: '/Music/q5.mp3');

      final payload = VyraWidgetPayload.fromState(
        currentSong: current,
        isPlaying: true,
        positionMs: 64200,
        durationMs: 215000,
        currentArtworkPath: '/cache/artwork_cache_v2/song_101.jpg',
        favoriteIds: const {'101'},
        streakDays: 5,
        quickSongs: [q1, q2, q3, q4, q5],
        artworkPathBySongKey: {
          VyraWidgetPayload.songArtworkCacheKey(q1): '/cache/artwork_cache_v2/song_201.jpg',
          VyraWidgetPayload.songArtworkCacheKey(q2): '',
          VyraWidgetPayload.songArtworkCacheKey(q3): '/cache/artwork_cache_v2/song_203.jpg',
        },
        updatedAtMs: 1735600000000,
      );

      final map = payload.toMap();
      expect(map['trackId'], '101');
      expect(map['title'], 'Starlight Drive');
      expect(map['artist'], 'Nova Pulse');
      expect(map['isPlaying'], isTrue);
      expect(map['positionMs'], 64200);
      expect(map['durationMs'], 215000);
      expect(map['artworkPath'], '/cache/artwork_cache_v2/song_101.jpg');
      expect(map['isFavorite'], isTrue);
      expect(map['streakDays'], 5);
      expect(map['updatedAtMs'], 1735600000000);

      final quick = map['quickTracks'] as List<Map<String, Object?>>;
      expect(quick.length, 4);
      expect(quick[0]['id'], '201');
      expect(quick[0]['artworkPath'], '/cache/artwork_cache_v2/song_201.jpg');
      expect(quick[1]['id'], '202');
      expect(quick[1]['artworkPath'], '');
      expect(quick[3]['id'], '204');
      expect(quick[3]['artworkPath'], '');
    });

    test('strictly clears artworkPath when active track has no embedded cover', () {
      final trackWithNoArt = _song(
        id: '303',
        title: 'Raw Acoustic',
        artist: 'Indie Artist',
        filePath: '/Music/raw.mp3',
      );
      final payload = VyraWidgetPayload.fromState(
        currentSong: trackWithNoArt,
        isPlaying: false,
        positionMs: 12000,
        durationMs: 0,
        currentArtworkPath: null,
        favoriteIds: const {},
        streakDays: 0,
        quickSongs: const [],
        artworkPathBySongKey: {
          VyraWidgetPayload.songArtworkCacheKey(
            _song(id: '999', title: 'Previous Song', artist: 'Old', filePath: '/Music/old.mp3'),
          ): '/cache/artwork_cache_v2/song_999.jpg',
        },
        updatedAtMs: 1735600001000,
      );

      final map = payload.toMap();
      expect(map['artworkPath'], '');
      expect(map['durationMs'], 180000); // Falls back to currentSong.durationMs
      expect(map['positionMs'], 12000);
      expect(map['isFavorite'], isFalse);
    });

    test('idle state clears all track fields with zero fake placeholder names', () {
      final payload = VyraWidgetPayload.fromState(
        currentSong: null,
        isPlaying: true,
        positionMs: 45000,
        durationMs: 200000,
        currentArtworkPath: '/cache/artwork_cache_v2/stale.jpg',
        favoriteIds: const {'123'},
        streakDays: 3,
        quickSongs: [_song(id: '10', title: 'Library One', artist: 'Artist One')],
        artworkPathBySongKey: const {},
        updatedAtMs: 1735600002000,
      );

      final map = payload.toMap();
      expect(payload.hasTrack, isFalse);
      expect(map['trackId'], '');
      expect(map['title'], '');
      expect(map['artist'], '');
      expect(map['isPlaying'], isFalse);
      expect(map['positionMs'], 0);
      expect(map['durationMs'], 0);
      expect(map['artworkPath'], '');
      expect(map['isFavorite'], isFalse);
      expect(map['streakDays'], 3);
      expect((map['quickTracks'] as List).length, 1);
    });

    test('clamps negative or out-of-range position and streak safely', () {
      final s = _song(id: '1', title: 'Bounded', artist: 'Artist', durationMs: 100000);
      final payload = VyraWidgetPayload.fromState(
        currentSong: s,
        isPlaying: false,
        positionMs: 999999,
        durationMs: 100000,
        currentArtworkPath: '',
        favoriteIds: const {},
        streakDays: -7,
        quickSongs: const [],
        artworkPathBySongKey: const {},
      );
      expect(payload.positionMs, 100000);
      expect(payload.streakDays, 0);
    });
  });

  group('AndroidVyraPlatformBridge widget channel', () {
    const channel = MethodChannel(AndroidVyraPlatformBridge.channelName);

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('forwards updateHomeWidget and consumePendingWidgetCommand cleanly', () async {
      final recorded = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        recorded.add(call);
        if (call.method == 'updateHomeWidget') return true;
        if (call.method == 'consumePendingWidgetCommand') {
          return {'command': 'play_track', 'trackId': '42'};
        }
        return null;
      });

      final bridge = AndroidVyraPlatformBridge(channel: channel);
      await bridge.updateHomeWidget({'trackId': '42', 'title': 'Test Track'});
      final pending = await bridge.consumePendingWidgetCommand();

      expect(recorded.map((c) => c.method).toList(), [
        'updateHomeWidget',
        'consumePendingWidgetCommand',
      ]);
      expect(pending, {'command': 'play_track', 'trackId': '42'});
    });

    test('streams incoming onWidgetCommand callbacks from native', () async {
      final bridge = AndroidVyraPlatformBridge(channel: channel);
      final events = <Map<String, String>>[];
      final sub = bridge.widgetCommands.listen(events.add);

      final codec = const StandardMethodCodec();
      final bytes = codec.encodeMethodCall(
        const MethodCall('onWidgetCommand', {'command': 'play_pause', 'trackId': ''}),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(channel.name, bytes, (_) {});

      await Future<void>.delayed(Duration.zero);
      expect(events, [
        {'command': 'play_pause', 'trackId': ''},
      ]);
      await sub.cancel();
    });
  });

  group('Android home-screen widget manifest & resource verification', () {
    final androidRoot = Directory('android/app/src/main');

    test('registers all 3 widget providers and action receiver with clean flags', () {
      final manifest = File('${androidRoot.path}/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android:allowBackup="false"'));
      expect(manifest, contains('android:hasFragileUserData="false"'));
      expect(manifest, contains('com.vyra.music.notification_icon'));
      expect(manifest, contains('.VyraNowPlayingWidgetProvider'));
      expect(manifest, contains('.VyraMiniBarWidgetProvider'));
      expect(manifest, contains('.VyraPlayerShelfWidgetProvider'));
      expect(manifest, contains('.VyraWidgetActionReceiver'));
      expect(manifest, contains('@xml/vyra_widget_now_playing_info'));
      expect(manifest, contains('@xml/vyra_widget_mini_bar_info'));
      expect(manifest, contains('@xml/vyra_widget_player_shelf_info'));
    });

    test('configures previewLayout, previewImage, and Day/Night color parity', () {
      for (final info in [
        'vyra_widget_now_playing_info.xml',
        'vyra_widget_mini_bar_info.xml',
        'vyra_widget_player_shelf_info.xml',
      ]) {
        final xml = File('${androidRoot.path}/res/xml/$info').readAsStringSync();
        expect(xml, contains('android:previewLayout='));
        expect(xml, contains('android:previewImage='));
        expect(xml, contains('android:targetCellWidth='));
        expect(xml, contains('android:targetCellHeight='));
        expect(xml, contains('android:resizeMode="horizontal|vertical"'));
      }

      final lightColors = File('${androidRoot.path}/res/values/colors.xml').readAsStringSync();
      final darkColors = File('${androidRoot.path}/res/values-night/colors.xml').readAsStringSync();
      expect(lightColors, contains('#FFFF3B30'));
      expect(lightColors, contains('#FF000000'));
      expect(lightColors, contains('#FF6E6E73'));
      expect(darkColors, contains('#FFFF453A'));
      expect(darkColors, contains('#FFFFFFFF'));
      expect(darkColors, contains('#FF8E8E93'));
    });

    test('uses immutable PendingIntents and contains zero forbidden copy', () {
      final updater =
          File('${androidRoot.path}/kotlin/com/vyra/music/VyraWidgetUpdater.kt')
              .readAsStringSync();
      expect(updater, contains('PendingIntent.FLAG_IMMUTABLE'));
      expect(updater, contains('PendingIntent.FLAG_UPDATE_CURRENT'));
      expect(updater, isNot(contains('Song Name')));
      expect(updater, isNot(contains('Tap Play to start')));

      final strings = File('${androidRoot.path}/res/values/strings.xml').readAsStringSync();
      expect(strings, contains('VYRA Now Playing'));
      expect(strings, contains('VYRA Mini Bar'));
      expect(strings, contains('VYRA Player &amp; Shelf'));
      expect(strings.toLowerCase(), isNot(contains('3d')));
      expect(strings.toLowerCase(), isNot(contains('vfx')));

      for (final layout in [
        'widget_now_playing.xml',
        'widget_mini_bar.xml',
        'widget_player_shelf.xml',
        'widget_now_playing_preview.xml',
        'widget_mini_bar_preview.xml',
        'widget_player_shelf_preview.xml',
      ]) {
        final content = File('${androidRoot.path}/res/layout/$layout').readAsStringSync();
        expect(content, isNot(contains('Song Name')));
        expect(content, isNot(contains('Tap Play to start')));
      }
    });
  });
}
