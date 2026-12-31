import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyra/audio/vyra_audio_handler.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/core/platform/ios_stub_vyra_platform_bridge.dart';
import 'package:vyra/data/db/vyra_database.dart';
import 'package:vyra/data/settings/vyra_settings_repository.dart';
import 'package:vyra/features/lyrics/lyrics_repository.dart';
import 'package:vyra/features/player/classic_player_screen.dart';
import 'package:vyra/providers/vyra_providers.dart';
import 'package:vyra/providers/vyra_ui_providers.dart';
import 'package:vyra/ui/theme/vyra_theme.dart';

class _NoOpAudioHandler extends Fake implements VyraAudioHandler {
  final VyraPlaybackSnapshot _snap;
  _NoOpAudioHandler(this._snap);

  @override
  VyraPlaybackSnapshot get snapshot => _snap;

  @override
  Stream<VyraPlaybackSnapshot> get snapshotStream => Stream.value(_snap);

  @override
  Stream<Duration> get positionStream => const Stream<Duration>.empty();
}

class _NoOpDatabase extends Fake implements VyraDatabase {
  @override
  Future<Set<String>> getFavoriteIds() async => const {};

  @override
  Future<EmbeddedLyricsResult?> getCachedLyrics(String songId) async => null;
}

class _NoOpFavoritesNotifier extends FavoritesNotifier {
  @override
  Set<String> build() => const {};
}

class _NoOpLyricsNotifier extends ActiveLyricsNotifier {
  @override
  Map<String, LyricsData?> build() => const {};

  @override
  Future<LyricsData?> ensureLoaded(Song song) async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Media notification 5-slot controls & Android resources', () {
    test('builds 5 controls with Shuffle left CustomAction and Repeat right CustomAction', () {
      final offControls = VyraAudioHandler.buildMediaControls(
        playing: false,
        shuffleEnabled: false,
        repeatMode: VyraRepeatMode.off,
      );
      expect(offControls.length, 5);
      expect(offControls[0].customAction?.name, kVyraNotifActionShuffle);
      expect(offControls[0].androidIcon, 'drawable/ic_notif_shuffle');
      expect(offControls[1].action, MediaAction.skipToPrevious);
      expect(offControls[2].action, MediaAction.play);
      expect(offControls[3].action, MediaAction.skipToNext);
      expect(offControls[4].customAction?.name, kVyraNotifActionRepeat);
      expect(offControls[4].androidIcon, 'drawable/ic_notif_repeat');

      final activeControls = VyraAudioHandler.buildMediaControls(
        playing: true,
        shuffleEnabled: true,
        repeatMode: VyraRepeatMode.one,
      );
      expect(activeControls[0].androidIcon, 'drawable/ic_notif_shuffle_on');
      expect(activeControls[2].action, MediaAction.pause);
      expect(activeControls[4].androidIcon, 'drawable/ic_notif_repeat_one');

      final allControls = VyraAudioHandler.buildMediaControls(
        playing: true,
        shuffleEnabled: true,
        repeatMode: VyraRepeatMode.all,
      );
      expect(allControls[4].androidIcon, 'drawable/ic_notif_repeat_all');
    });

    test('notification icons, keep.xml, and pulse comet sky asset exist cleanly', () {
      final drawables = 'android/app/src/main/res/drawable';
      for (final name in [
        'ic_vyra_notif.xml',
        'ic_notif_shuffle.xml',
        'ic_notif_shuffle_on.xml',
        'ic_notif_repeat.xml',
        'ic_notif_repeat_all.xml',
        'ic_notif_repeat_one.xml',
      ]) {
        final f = File('$drawables/$name');
        expect(f.existsSync(), isTrue, reason: 'Missing $name');
        expect(f.readAsStringSync(), contains('<vector'));
      }

      // Ensure old legacy notification vector path is replaced with current beamed eighth-note logo
      final notifXml = File('$drawables/ic_vyra_notif.xml').readAsStringSync();
      expect(notifXml, isNot(contains('M9.6,6.5 C8.3,5.8')));
      expect(notifXml, contains('M18.6,3.2'));

      final keepXml = File('android/app/src/main/res/raw/keep.xml').readAsStringSync();
      expect(keepXml, contains('@drawable/ic_vyra_notif'));
      expect(keepXml, contains('@drawable/ic_notif_*'));

      final cometSky = File('assets/images/pulse_comet_sky.jpg');
      expect(cometSky.existsSync(), isTrue);
      expect(cometSky.lengthSync(), greaterThan(10000));
    });

    test('audio handler configures artwork downscaling and notification color', () {
      final src = File('lib/audio/vyra_audio_handler.dart').readAsStringSync();
      expect(src, contains('artDownscaleWidth: 320'));
      expect(src, contains('artDownscaleHeight: 320'));
      expect(src, contains('notificationColor: Color(0xFF1C1C1E)'));
      expect(src, contains("androidNotificationIcon: 'drawable/ic_vyra_notif'"));
      expect(src, contains('_syncNotificationArtworkForSong'));
    });
  });

  group('Classic Player top-right capsule pill vertical dividers', () {
    testWidgets('shows 1px divider between EQ & menu in normal mode and between ABC | 文A | Q in lyrics mode at 360x740 @1.15x', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = VyraSettingsRepository(prefs);
      const song = Song(
        id: 's1',
        title: 'Midnight Signal',
        artist: 'Luna',
        album: 'Skylines',
        albumId: 'a1',
        durationMs: 210000,
      );
      final fakeAudio = _NoOpAudioHandler(
        const VyraPlaybackSnapshot(
          currentSong: song,
          queue: [song],
          currentIndex: 0,
          durationMs: 210000,
        ),
      );

      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vyraSettingsRepoProvider.overrideWithValue(repo),
            vyraDatabaseProvider.overrideWithValue(_NoOpDatabase()),
            vyraPlatformBridgeProvider.overrideWithValue(const StubVyraPlatformBridge()),
            vyraAudioHandlerProvider.overrideWithValue(fakeAudio),
            favoriteIdsProvider.overrideWith(_NoOpFavoritesNotifier.new),
            activeLyricsProvider.overrideWith(_NoOpLyricsNotifier.new),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.dark),
            home: Scaffold(
              body: ClassicPlayerScreen(
                song: song,
                isVisible: true,
                onCollapse: () {},
                onOpenAlbum: (_) {},
                onOpenArtist: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Normal mode: `[Horizontal EQ | ⋮]` (1px line + 3px horizontal margin on each side = 7px outer box)
      final mainDiv = find.byKey(const ValueKey('classic_pill_div_main'));
      expect(mainDiv, findsOneWidget);
      final mainContainer = tester.widget<Container>(mainDiv);
      expect(mainContainer.constraints?.maxWidth, closeTo(1.0, 0.01));
      expect(tester.getSize(mainDiv).height, closeTo(16.0, 0.01));
      expect(tester.takeException(), isNull);

      // Switch to Lyrics mode
      await tester.tap(find.byKey(const ValueKey('classic_lyrics_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Lyrics mode: `[ABC | 文A | Q]` with 2 dividers and NO `⋮`
      expect(find.byKey(const ValueKey('classic_pill_div_lyrics_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('classic_pill_div_lyrics_2')), findsOneWidget);
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
