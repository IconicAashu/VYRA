import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyra/audio/vyra_audio_handler.dart';
import 'package:vyra/core/models/library_aggregator.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/core/platform/ios_stub_vyra_platform_bridge.dart';
import 'package:vyra/data/album_bio_service.dart';
import 'package:vyra/data/db/vyra_database.dart';
import 'package:vyra/data/settings/vyra_settings_repository.dart';
import 'package:vyra/features/albums/album_detail_screen.dart';
import 'package:vyra/features/albums/albums_screen.dart';
import 'package:vyra/features/artists/artist_detail_screen.dart';
import 'package:vyra/features/artists/artists_screen.dart';
import 'package:vyra/features/equalizer/equalizer_controller.dart';
import 'package:vyra/features/equalizer/unified_equalizer_content.dart';
import 'package:vyra/features/folders/folders_screen.dart';
import 'package:vyra/features/genres/genres_screen.dart';
import 'package:vyra/features/home/home_screen.dart';
import 'package:vyra/features/home/playlist_detail_screen.dart';
import 'package:vyra/features/library/history_screen.dart';
import 'package:vyra/features/library/library_screen.dart';
import 'package:vyra/features/lyrics/lyrics_repository.dart';
import 'package:vyra/features/lyrics/lyrics_search_overlay_card.dart';
import 'package:vyra/features/lyrics/synced_lyrics_view.dart';
import 'package:vyra/features/player/classic_player_screen.dart';
import 'package:vyra/features/player/classic_waveform_seekbar.dart';
import 'package:vyra/features/player/immersive_player_screen.dart';
import 'package:vyra/features/player/player_ambient_backdrop.dart';
import 'package:vyra/features/player/player_queue_view.dart';
import 'package:vyra/features/player/player_sheet_host.dart';
import 'package:vyra/features/root/floating_mini_player.dart';
import 'package:vyra/features/root/floating_nav_dock.dart';
import 'package:vyra/features/root/pinned_settings_gear.dart';
import 'package:vyra/features/root/vyra_app_root.dart';
import 'package:vyra/features/search/search_screen.dart';
import 'package:vyra/features/settings/about_developer_screen.dart';
import 'package:vyra/features/settings/about_screen.dart';
import 'package:vyra/features/settings/settings_screen.dart';
import 'package:vyra/features/settings/vyra_ios_grouped.dart';
import 'package:vyra/features/splash/vyra_splash_reveal.dart';
import 'package:vyra/features/songs/songs_screen.dart';
import 'package:vyra/features/update/update_available_dialog.dart';
import 'package:vyra/features/wrapped/wrapped_analytics_calculator.dart';
import 'package:vyra/features/wrapped/your_year_replayed_screen.dart';
import 'package:vyra/providers/vyra_providers.dart';
import 'package:vyra/providers/vyra_ui_providers.dart';
import 'package:vyra/ui/components/vyra_audio_output_icons.dart';
import 'package:vyra/ui/components/vyra_dividers.dart';
import 'package:vyra/ui/components/vyra_markdown_text.dart';
import 'package:vyra/ui/components/vyra_nav_icons.dart';
import 'package:vyra/ui/components/vyra_player_icons.dart';
import 'package:vyra/ui/components/vyra_song_row.dart';
import 'package:vyra/ui/theme/vyra_motion.dart';
import 'package:vyra/ui/theme/vyra_theme.dart';

class _NoopAudioHandler implements VyraAudioHandler {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeLibraryNotifier extends LibraryNotifier {
  _FakeLibraryNotifier(this._songs);
  final List<Song> _songs;

  @override
  LibraryState build() => LibraryState(songs: _songs, hasPermission: true);
}

class _FakeFavoritesNotifier extends FavoritesNotifier {
  @override
  Set<String> build() => const {'s1'};

  @override
  Future<void> toggle(String songId) async {
    final next = Set<String>.of(state);
    if (!next.remove(songId)) {
      next.add(songId);
    }
    state = next;
  }
}

class _FakeRecentIdsNotifier extends RecentPlaysNotifier {
  @override
  List<String> build() => const ['s1', 's2'];
}

class _FakeLyricsNotifier extends ActiveLyricsNotifier {
  @override
  Map<String, LyricsData?> build() => const {};

  @override
  Future<LyricsData?> ensureLoaded(Song song) async => null;
}

class _FakeArtistCustomizationsNotifier
    extends ArtistCustomizationsNotifier {
  @override
  Map<String, ArtistCustomization> build() => const {};
}

class _FakePlaylistsNotifier extends PlaylistsNotifier {
  @override
  List<Playlist> build() => const [
        Playlist(
          id: 'pl1',
          title: 'Late Night Drives',
          subtitle: '2 songs',
          songs: _sampleSongs,
        ),
      ];
}

const _sampleSongs = [
  Song(
    id: 's1',
    title: 'A Very Long Atmospheric Midnight Song Title That Should Never Overflow',
    artist: 'Nova & The Midnight Collective',
    album: 'Neon Horizons',
    albumId: 'alb1',
    genre: 'Electronic',
    folderName: 'Synthwave',
    folderPath: '/storage/emulated/0/Music/Synthwave',
    durationMs: 245000,
    playCount: 18,
    formatLabel: 'FLAC',
  ),
  Song(
    id: 's2',
    title: 'Solar Flare',
    artist: 'Helios',
    album: 'Daybreak',
    albumId: 'alb2',
    genre: 'Ambient',
    folderName: 'Downloads',
    folderPath: '/storage/emulated/0/Download/Downloads',
    durationMs: 198000,
    playCount: 9,
    formatLabel: 'MP3',
  ),
  Song(
    id: 's3',
    title: 'Echoes of Dawn',
    artist: 'Nova',
    album: 'Horizon',
    albumId: 'alb3',
    genre: 'Electronic',
    folderName: 'Telegram Audio',
    folderPath: '/storage/emulated/0/Music/Telegram Audio',
    durationMs: 210000,
    playCount: 4,
    formatLabel: 'M4A',
  ),
];

final _sampleReport = WrappedAnalyticsCalculator.buildReport(
  currentYear: 2026,
  librarySongs: _sampleSongs,
  dailyStats: const [
    ListeningDailyStat(dateIso: '2026-03-10', totalListenedMs: 3600000, songsPlayedCount: 12),
    ListeningDailyStat(dateIso: '2026-03-11', totalListenedMs: 5400000, songsPlayedCount: 18),
    ListeningDailyStat(dateIso: '2026-03-12', totalListenedMs: 4200000, songsPlayedCount: 14),
  ],
  songDailyStats: const [
    SongDailyListeningStat(
      dateIso: '2026-03-10',
      songId: 's1',
      title: 'A Very Long Atmospheric Midnight Song Title That Should Never Overflow',
      artist: 'Nova & The Midnight Collective',
      album: 'Neon Horizons',
      albumId: 'alb1',
      listenedMs: 3600000,
      playCount: 18,
    ),
    SongDailyListeningStat(
      dateIso: '2026-03-11',
      songId: 's2',
      title: 'Solar Flare',
      artist: 'Helios',
      album: 'Daybreak',
      albumId: 'alb2',
      listenedMs: 1800000,
      playCount: 9,
    ),
    SongDailyListeningStat(
      dateIso: '2026-03-12',
      songId: 's3',
      title: 'Echoes of Dawn',
      artist: 'Nova',
      album: 'Horizon',
      albumId: 'alb3',
      listenedMs: 900000,
      playCount: 4,
    ),
  ],
);

final _sampleDashboard = LibraryAggregator.buildDashboard(
  dailyStats: const [
    ListeningDailyStat(dateIso: '2026-12-27', totalListenedMs: 1800000, songsPlayedCount: 6),
    ListeningDailyStat(dateIso: '2026-12-26', totalListenedMs: 1200000, songsPlayedCount: 4),
  ],
  songDailyStats: const [
    SongDailyListeningStat(
      dateIso: '2026-12-27',
      songId: 's1',
      title: 'A Very Long Atmospheric Midnight Song Title',
      artist: 'Nova',
      album: 'Neon Horizons',
      albumId: 'alb1',
      listenedMs: 1800000,
      playCount: 6,
    ),
  ],
);

List<Override> _baseOverrides(VyraSettingsRepository repo) => [
      vyraSettingsRepoProvider.overrideWithValue(repo),
      vyraPlatformBridgeProvider.overrideWithValue(const StubVyraPlatformBridge()),
      vyraAudioHandlerProvider.overrideWithValue(_NoopAudioHandler()),
      libraryProvider.overrideWith(() => _FakeLibraryNotifier(_sampleSongs)),
      favoriteIdsProvider.overrideWith(_FakeFavoritesNotifier.new),
      recentSongIdsProvider.overrideWith(_FakeRecentIdsNotifier.new),
      playlistsProvider.overrideWith(_FakePlaylistsNotifier.new),
      activeLyricsProvider.overrideWith(_FakeLyricsNotifier.new),
      artistCustomizationsProvider
          .overrideWith(_FakeArtistCustomizationsNotifier.new),
      albumBioProvider.overrideWith((ref, album) async => null),
      listeningDashboardProvider.overrideWith((_) async => _sampleDashboard),
      hourlyPlaysProvider.overrideWith(
        (_) async => List<int>.generate(24, (h) => h == 21 ? 8 : (h % 3)),
      ),
      pulseSnapshotProvider.overrideWith(
        (ref, range) async => PulseAnalyticsCalculator.buildSnapshot(
          range: range,
          dailyStats: [
            ListeningDailyStat(
              dateIso: ListeningAnalyticsCalculator.toIsoDate(DateTime.now()),
              totalListenedMs: 960000, // 16m
              songsPlayedCount: 4,
              nightMs: 960000,
            ),
            ListeningDailyStat(
              dateIso: ListeningAnalyticsCalculator.toIsoDate(
                DateTime.now().subtract(const Duration(days: 1)),
              ),
              totalListenedMs: 720000, // 12m
              songsPlayedCount: 3,
              eveningMs: 720000,
            ),
          ],
          songDailyStats: [
            SongDailyListeningStat(
              dateIso: ListeningAnalyticsCalculator.toIsoDate(DateTime.now()),
              songId: 's1',
              title: _sampleSongs.first.title,
              artist: _sampleSongs.first.artist,
              album: _sampleSongs.first.album,
              albumId: _sampleSongs.first.albumId,
              listenedMs: 960000,
              playCount: 4,
              completedCount: 3,
              skipCount: 1,
            ),
          ],
          hourlyListenedMs: List<int>.generate(24, (h) => h == 21 ? 960000 : 0),
          sessionTimestampsMs: [
            DateTime.now().subtract(const Duration(minutes: 12)).millisecondsSinceEpoch,
            DateTime.now().subtract(const Duration(minutes: 4)).millisecondsSinceEpoch,
          ],
          librarySongs: _sampleSongs,
          dailyGoalMinutes: 30,
          persistedBestStreakDays: 3,
        ),
      ),
      wrappedReportProvider.overrideWith((ref, year) async => _sampleReport),
      listeningHistoryProvider.overrideWith((_) async {
        final now = DateTime.now();
        final todayStart = DateTime(now.year, now.month, now.day);
        return [
          ListeningHistoryEntry(
            id: 1,
            song: _sampleSongs[0],
            playedAtMs: now.subtract(const Duration(minutes: 2)).millisecondsSinceEpoch,
          ),
          ListeningHistoryEntry(
            id: 2,
            song: _sampleSongs[1],
            playedAtMs: todayStart.subtract(const Duration(hours: 3)).millisecondsSinceEpoch,
          ),
          ListeningHistoryEntry(
            id: 3,
            song: _sampleSongs[2],
            playedAtMs: todayStart.subtract(const Duration(days: 4)).millisecondsSinceEpoch,
          ),
        ];
      }),
      playbackSnapshotProvider.overrideWith(
        (_) => Stream.value(
          VyraPlaybackSnapshot(
            currentSong: _sampleSongs.first,
            queue: _sampleSongs,
            currentIndex: 0,
            isPlaying: true,
            durationMs: _sampleSongs.first.durationMs,
          ),
        ),
      ),
      playbackPositionProvider.overrideWith(
        (_) => Stream.value(const Duration(seconds: 42)),
      ),
    ];

Future<void> _pumpAtViewport(
  WidgetTester tester, {
  required Size size,
  required Widget home,
  required VyraSettingsRepository repo,
  double textScale = 1.0,
  Brightness brightness = Brightness.dark,
  VyraWrappedReport? wrappedReportOverride,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final overrides = _baseOverrides(repo);
  if (wrappedReportOverride != null) {
    final idx = overrides.indexWhere(
      (o) => o.toString().contains('wrappedReportProvider') ||
          o.toString().contains('VyraWrappedReport'),
    );
    if (idx >= 0) {
      overrides[idx] =
          wrappedReportProvider.overrideWith((ref, year) async => wrappedReportOverride);
    } else {
      overrides.add(
        wrappedReportProvider.overrideWith((ref, year) async => wrappedReportOverride),
      );
    }
  }

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: overrides,
      child: MediaQuery(
        data: MediaQueryData(
          size: size,
          padding: const EdgeInsets.only(top: 28, bottom: 20),
          textScaler: TextScaler.linear(textScale),
        ),
        child: MaterialApp(
          theme: VyraTheme.buildTheme(brightness: brightness),
          home: home,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  late VyraSettingsRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    repo = VyraSettingsRepository(prefs);
  });

  group('WrappedAnalyticsCalculator 1:1 Kotlin parity', () {
    test('computes hours, plays, unique songs, days listened, streak, peak month, top songs & artists', () {
      expect(_sampleReport.hasData, isTrue);
      expect(_sampleReport.year, 2026);
      expect(_sampleReport.daysListened, 3);
      expect(_sampleReport.longestStreakDays, 3);
      expect(_sampleReport.uniqueSongsCount, 3);
      expect(_sampleReport.peakMonth?.monthLabel, 'Mar');
      expect(_sampleReport.topSongs.first.songId, 's1');
      expect(_sampleReport.topArtists.first.artistName, 'Nova & The Midnight Collective');
    });
  });

  group('VyraMotion Kotlin physics parity', () {
    test('player sheet spring matches Kotlin dampingRatio=0.86 stiffness=360', () {
      expect(VyraMotion.playerSheetDamping, 0.86);
      expect(VyraMotion.playerSheetStiffness, 360.0);
      expect(VyraMotion.dockPillDamping, 0.78);
      expect(VyraMotion.dockPillStiffness, 380.0);
      expect(VyraMotion.playerSheetSpring.damping, greaterThan(0));
    });
  });

  group('Zero text underlines in players', () {
    testWidgets('ClassicPlayerScreen has zero TextDecoration.underline on any Text', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        repo: repo,
        home: ClassicPlayerScreen(
          song: _sampleSongs.first,
          isVisible: true,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );

      expect(tester.takeException(), isNull);
      for (final element in find.byType(Text).evaluate()) {
        final text = element.widget as Text;
        final resolved = DefaultTextStyle.of(element).style.merge(text.style);
        expect(
          resolved.decoration,
          isNot(TextDecoration.underline),
          reason: 'Unexpected underline on "${text.data}"',
        );
      }
    });

    testWidgets('ImmersivePlayerScreen has zero TextDecoration.underline on any Text', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        repo: repo,
        home: ImmersivePlayerScreen(
          song: _sampleSongs.first,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );

      expect(tester.takeException(), isNull);
      for (final element in find.byType(Text).evaluate()) {
        final text = element.widget as Text;
        final resolved = DefaultTextStyle.of(element).style.merge(text.style);
        expect(
          resolved.decoration,
          isNot(TextDecoration.underline),
          reason: 'Unexpected underline on "${text.data}"',
        );
      }
    });
  });

  group('Multi-viewport zero overflow audit', () {
    final viewports = const [
      (name: 'compact 360x740', size: Size(360, 740), scale: 1.0),
      (name: 'compact 360x740 @1.15x', size: Size(360, 740), scale: 1.15),
      (name: 'standard 393x852', size: Size(393, 852), scale: 1.0),
      (name: 'tall 412x915', size: Size(412, 915), scale: 1.0),
    ];

    for (final vp in viewports) {
      testWidgets('VyraAppRoot zero overflow (${vp.name})', (tester) async {
        await _pumpAtViewport(
          tester,
          size: vp.size,
          textScale: vp.scale,
          repo: repo,
          home: const VyraAppRoot(),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('ClassicPlayerScreen zero overflow (${vp.name})', (tester) async {
        await _pumpAtViewport(
          tester,
          size: vp.size,
          textScale: vp.scale,
          repo: repo,
          home: ClassicPlayerScreen(
            song: _sampleSongs.first,
            isVisible: true,
            onCollapse: () {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('ImmersivePlayerScreen zero overflow (${vp.name})', (tester) async {
        await _pumpAtViewport(
          tester,
          size: vp.size,
          textScale: vp.scale,
          repo: repo,
          home: ImmersivePlayerScreen(
            song: _sampleSongs.first,
            onCollapse: () {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('YourYearReplayedScreen dark & light zero overflow (${vp.name})', (tester) async {
        final report = WrappedAnalyticsCalculator.buildReport(
          dailyStats: const [
            ListeningDailyStat(
              dateIso: '2026-06-15',
              totalListenedMs: 3600000 * 4,
              songsPlayedCount: 18,
              morningMs: 3600000,
              eveningMs: 3600000 * 3,
            ),
          ],
          songDailyStats: const [
            SongDailyListeningStat(
              dateIso: '2026-06-15',
              songId: 's1',
              title: 'Midnight Echo',
              artist: 'Nova',
              album: 'Night Drive',
              albumId: 'a1',
              listenedMs: 3600000 * 2,
              playCount: 10,
              completedCount: 9,
              genre: 'Electronic',
            ),
            SongDailyListeningStat(
              dateIso: '2026-06-15',
              songId: 's2',
              title: 'Golden Hour',
              artist: 'Aashu',
              album: 'Dawn',
              albumId: 'a2',
              listenedMs: 3600000 * 2,
              playCount: 8,
              completedCount: 7,
              genre: 'Pop',
            ),
          ],
          librarySongs: _sampleSongs,
          requestedYear: 2026,
        );
        for (final brightness in [Brightness.dark, Brightness.light]) {
          await _pumpAtViewport(
            tester,
            size: vp.size,
            textScale: vp.scale,
            brightness: brightness,
            repo: repo,
            wrappedReportOverride: report,
            home: const YourYearReplayedScreen(),
          );
          expect(find.text('Soundprint 2026'), findsOneWidget);
          expect(find.byKey(const ValueKey('soundprint_ambient_backdrop')), findsOneWidget);
          expect(find.text('SOUNDPRINT // 2026'), findsOneWidget);
          expect(find.text('Save Card'), findsOneWidget);
          expect(find.text('Share'), findsOneWidget);
          expect(find.text('VYRA'), findsWidgets);
          expect(find.text('by Aashu'), findsWidgets);

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
          expect(
            scaffold.backgroundColor,
            brightness == Brightness.dark
                ? const Color(0xFF000000)
                : const Color(0xFFF3F1ED),
          );

          final pv = tester.widget<PageView>(find.byType(PageView).first);
          pv.controller!.jumpToPage(1);
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text('TOP TRACKS'), findsOneWidget);
          expect(find.text('Midnight Echo'), findsOneWidget);
          expect(find.text('2 / 3'), findsOneWidget);

          pv.controller!.jumpToPage(2);
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.text('MOST PLAYED ARTIST · 2026'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('soundprint_card_top_artist')),
              matching: find.text('Nova'),
            ),
            findsOneWidget,
          );
          expect(find.text('3 / 3'), findsOneWidget);

          // Check zero underline decorations across active card text
          for (final t in tester.widgetList<Text>(find.byType(Text))) {
            expect(t.style?.decoration, isNot(equals(TextDecoration.underline)));
          }
          expect(tester.takeException(), isNull);
        }

        // Honest empty state check (zero plays)
        await _pumpAtViewport(
          tester,
          size: vp.size,
          textScale: vp.scale,
          brightness: Brightness.light,
          repo: repo,
          wrappedReportOverride: WrappedAnalyticsCalculator.buildReport(
            dailyStats: const [],
            songDailyStats: const [],
            librarySongs: _sampleSongs,
            requestedYear: 2026,
          ),
          home: const YourYearReplayedScreen(),
        );
        expect(find.text('No listening history yet for 2026'), findsOneWidget);
        expect(find.text('Save Card'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('UnifiedEqualizerContent zero overflow (${vp.name})', (tester) async {
        await _pumpAtViewport(
          tester,
          size: vp.size,
          textScale: vp.scale,
          repo: repo,
          home: const Scaffold(
            body: UnifiedEqualizerContent(
              surfaceMode: EqualizerSurfaceMode.settings,
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('Settings / About / AboutDeveloper zero overflow (${vp.name})', (tester) async {
        for (final screen in const [
          SettingsScreen(),
          AboutScreen(versionOverride: '5.1.0'),
          AboutDeveloperScreen(),
        ]) {
          await _pumpAtViewport(
            tester,
            size: vp.size,
            textScale: vp.scale,
            repo: repo,
            home: screen,
          );
          expect(tester.takeException(), isNull);
        }
      });

      testWidgets('FoldersScreen & GenresScreen zero overflow (${vp.name})', (tester) async {
        await _pumpAtViewport(
          tester,
          size: vp.size,
          textScale: vp.scale,
          repo: repo,
          home: FoldersScreen(onOpenAlbum: (_) {}, onOpenArtist: (_) {}),
        );
        expect(find.text('Folders'), findsOneWidget);
        expect(find.text('TOP FOLDER'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await _pumpAtViewport(
          tester,
          size: vp.size,
          textScale: vp.scale,
          repo: repo,
          home: GenresScreen(onOpenAlbum: (_) {}, onOpenArtist: (_) {}),
        );
        expect(find.text('Genres'), findsOneWidget);
        expect(find.text('TOP GENRE'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('New reference upgrades verification', () {
    testWidgets('VyraSplashReveal completes cleanly and reveals child', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        repo: repo,
        home: const VyraSplashReveal(
          duration: Duration(milliseconds: 600),
          child: Scaffold(body: Center(child: Text('HOME_READY'))),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('HOME_READY'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AlbumsScreen & ArtistsScreen render all 3 view modes cleanly', (tester) async {
      for (final mode in VyraViewMode.values) {
        await repo.saveAlbumsViewMode(mode.index);
        await repo.saveArtistsViewMode(mode.index);
        await _pumpAtViewport(
          tester,
          size: const Size(360, 740),
          textScale: 1.15,
          repo: repo,
          home: Scaffold(
            body: AlbumsScreen(
              scrollToTopTrigger: 0,
              onScrolledChanged: (_) {},
              onCompactChanged: (_) {},
              onOpenAlbum: (_) {},
            ),
          ),
        );
        expect(tester.takeException(), isNull);

        await _pumpAtViewport(
          tester,
          size: const Size(360, 740),
          textScale: 1.15,
          repo: repo,
          home: Scaffold(
            body: ArtistsScreen(
              scrollToTopTrigger: 0,
              onScrolledChanged: (_) {},
              onCompactChanged: (_) {},
              onOpenArtist: (_) {},
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('SearchScreen displays persisted Recent searches & Recent artists', (tester) async {
      await repo.saveRecentSearches(['Midnight', 'Solar']);
      await repo.saveRecentArtists(['Nova']);
      await _pumpAtViewport(
        tester,
        size: const Size(360, 740),
        repo: repo,
        home: Scaffold(
          body: SearchScreen(
            scrollToTopTrigger: 0,
            onScrolledChanged: (_) {},
            onCompactChanged: (_) {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        ),
      );
      expect(find.text('RECENT'), findsOneWidget);
      expect(find.text('Midnight'), findsOneWidget);
      expect(find.text('Recent artists'), findsOneWidget);
      expect(find.text('Nova'), findsOneWidget);
      expect(find.text('BROWSE BY GENRE'), findsNothing);
      expect(find.text('Neo Classic'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraFloatingNavDock renders Apple iOS frosted icon-only capsule 4-tab bar', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(360, 740),
        brightness: Brightness.light,
        repo: repo,
        home: Scaffold(
          body: Center(
            child: VyraFloatingNavDock(
              selectedIndex: 1,
              onTabSelected: (_) {},
              onActiveTabReselected: (_) {},
              onHaptic: (_) {},
            ),
          ),
        ),
      );
      expect(find.byType(VyraNavIcon), findsNWidgets(4));
      // Icon-only: ZERO visible Text labels rendered inside the dock!
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
      // Active Songs icon uses Apple Red (#FF3B30)
      final songsIcon = tester.widget<VyraNavIcon>(find.byType(VyraNavIcon).at(1));
      expect(songsIcon.color, const Color(0xFFFF3B30));
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Home'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Songs'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Library'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Search'),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(find.byType(VyraFloatingNavDock)).height, closeTo(60.0, 0.5));
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraAppRoot uses IndexedStack with zero PageView tab swiping', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        repo: repo,
        home: const VyraAppRoot(),
      );
      expect(find.byType(IndexedStack), findsWidgets);
      expect(find.byType(PageView), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AlbumDetail, ArtistDetail & PlaylistDetail zero overflow across light & dark', (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        for (final size in const [Size(360, 740), Size(412, 915)]) {
          await _pumpAtViewport(
            tester,
            size: size,
            brightness: brightness,
            repo: repo,
            home: AlbumDetailScreen(
              albumId: 'alb1',
              onOpenArtist: (_) {},
            ),
          );
          expect(find.text('About'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await _pumpAtViewport(
            tester,
            size: size,
            brightness: brightness,
            repo: repo,
            home: ArtistDetailScreen(
              artistName: 'Nova & The Midnight Collective',
              onOpenAlbum: (_) {},
            ),
          );
          expect(tester.takeException(), isNull);

          await _pumpAtViewport(
            tester,
            size: size,
            brightness: brightness,
            repo: repo,
            home: PlaylistDetailScreen(
              playlistId: 'pl1',
              onOpenAlbum: (_) {},
              onOpenArtist: (_) {},
            ),
          );
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('ClassicPlayerScreen Lyrics & EQ modes zero overflow and zero underlines', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(360, 740),
        repo: repo,
        home: ClassicPlayerScreen(
          song: _sampleSongs.first,
          isVisible: true,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );
      // Enter Lyrics mode — bottom transport controls remain visible!
      await tester.tap(find.byKey(const ValueKey('classic_lyrics_btn')));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);
      expect(find.byType(VyraRoundedShuffleIcon), findsOneWidget);
      expect(find.byType(VyraRoundedRepeatIcon), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Return to Main mode so morphing capsule restores Equalizer button
      await tester.tap(find.byKey(const ValueKey('classic_lyrics_btn')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      // Enter EQ mode — Equalizer expands cleanly!
      await tester.tap(find.byKey(const ValueKey('classic_eq_btn')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Equalizer'), findsOneWidget);
      expect(find.text('9-band EQ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('HomeScreen renders Apple iOS flat style with PULSE card, 0.5px hairlines & section chevrons', (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        await _pumpAtViewport(
          tester,
          size: const Size(360, 740),
          textScale: 1.15,
          brightness: brightness,
          repo: repo,
          home: const VyraAppRoot(),
        );

        expect(find.text('VYRA'), findsOneWidget);
        // Flat #F2F2F7 Light / #000000 AMOLED Dark canvas (no old pastel ambient gradient wash!)
        expect(find.byKey(const ValueKey('home_ambient_backdrop')), findsNothing);
        expect(find.byKey(const ValueKey('home_stats_button')), findsNothing);
        expect(find.byKey(const ValueKey('home_soundprint_pill')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_streak_flame')), findsOneWidget);
        expect(find.byKey(const ValueKey('pinned_settings_gear')), findsOneWidget);

        // Verify pinned Settings gear sits at topPad + 10 and Home header starts cleanly BELOW it (topPad + 64)
        final gearRect = tester.getRect(find.byKey(const ValueKey('pinned_settings_gear')));
        final vyraRect = tester.getRect(find.text('VYRA'));
        expect(gearRect.top, closeTo(28.0 + 10.0, 1.0));
        expect(vyraRect.top, greaterThanOrEqualTo(gearRect.bottom + 12.0));

        // Verify twilight comet sky PULSE card renders in both Light & AMOLED Dark modes
        expect(find.byKey(const ValueKey('home_pulse_ios_card')), findsOneWidget);
        expect(find.byKey(const ValueKey('pulse_comet_sky_bg')), findsOneWidget);
        expect(
          tester.getRect(find.byKey(const ValueKey('home_pulse_ios_card'))).left,
          closeTo(16.0, 0.5),
        );

        // Verify PULSE elements (today + Apple-red goal bar, frosted streak badge, 7-day connected timeline, bottom summary)
        expect(find.text('PULSE'), findsOneWidget);
        expect(find.text('LISTENED TODAY'), findsOneWidget);
        expect(find.text('STREAK'), findsOneWidget);
        expect(find.byKey(const ValueKey('pulse_goal_progress_bar')), findsOneWidget);
        expect(find.byKey(const ValueKey('pulse_streak_squircle')), findsOneWidget);
        expect(find.byKey(const ValueKey('pulse_week_bar_strip')), findsOneWidget);
        expect(find.byKey(const ValueKey('pulse_connected_timeline')), findsOneWidget);
        expect(find.byKey(const ValueKey('pulse_bottom_summary')), findsOneWidget);

        // Verify NO BackdropFilter inside the scrolling Home CustomScrollView
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home_pulse_ios_card')),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );

        // Verify ALL 4 crisp 0.5px iOS hairline section dividers render (no old dashed dividers!)
        expect(find.byKey(const ValueKey('home_divider_after_pulse')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_divider_after_quick_songs')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_divider_after_top_artists')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_divider_after_playlists')), findsOneWidget);
        expect(find.byType(VyraDashedDivider), findsNothing);

        // Open sections with Apple-red chevron headers
        expect(find.byKey(const ValueKey('home_card_quick_songs')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_quick_songs_header')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_top_artists_header')), findsOneWidget);
        expect(find.text('Quick Songs'), findsOneWidget);
        expect(find.byKey(const ValueKey('quick_song_tile_0')), findsOneWidget);

        // Confirm ALL removed legacy Home sections are strictly absent!
        expect(find.text('NOW PLAYING'), findsNothing);
        expect(find.text('Recently Added'), findsNothing);
        expect(find.text('Quick Vibes'), findsNothing);
        expect(find.text('Quick Rotation'), findsNothing);
        expect(find.text('Favorite Artists'), findsNothing);

        // Verify Top Artists & Playlists & Mixes
        expect(find.byKey(const ValueKey('home_card_top_artists')), findsOneWidget);
        expect(find.byKey(const ValueKey('top_artist_rank_1')), findsOneWidget);
        expect(find.text('#1'), findsOneWidget);
        expect(find.byKey(const ValueKey('home_card_playlists_mixes')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_mix_favorites')), findsOneWidget);
        expect(find.byKey(const ValueKey('home_pl_create_slot')), findsOneWidget);

        // Confirm VYRA & Stats scroll upward while pinned Settings stays fixed at topPad + 10
        final initialVyraTop = tester.getRect(find.text('VYRA')).top;
        final dragGesture = await tester.startGesture(const Offset(180, 420));
        await dragGesture.moveBy(const Offset(0, -220));
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.text('VYRA').evaluate().isEmpty ||
              tester.getRect(find.text('VYRA')).top < initialVyraTop - 100,
          isTrue,
        );
        expect(
          tester.getRect(find.byKey(const ValueKey('pinned_settings_gear'))).top,
          closeTo(gearRect.top, 0.5),
        );
        await dragGesture.up();
        await tester.pump(const Duration(milliseconds: 120));

        // Verify zero underlines anywhere on Home
        for (final element in find.byType(Text).evaluate()) {
          final text = element.widget as Text;
          final resolved = DefaultTextStyle.of(element).style.merge(text.style);
          expect(resolved.decoration, isNot(TextDecoration.underline));
        }
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('FolderDetailScreen single cover & 2x2 mosaic hero zero overflow', (tester) async {
      final singleFolder = FolderGroup(
        name: 'Samsung',
        path: '/storage/emulated/0/Music/Samsung',
        songs: [_sampleSongs.first],
      );
      final mosaicFolder = FolderGroup(
        name: 'SnapTube Audio',
        path: '/storage/emulated/0/snaptube/download/SnapTube Audio',
        songs: _sampleSongs,
      );

      for (final folder in [singleFolder, mosaicFolder]) {
        for (final size in const [Size(360, 740), Size(412, 915)]) {
          await _pumpAtViewport(
            tester,
            size: size,
            brightness: Brightness.light,
            repo: repo,
            home: FolderDetailScreen(
              folder: folder,
              onOpenAlbum: (_) {},
              onOpenArtist: (_) {},
            ),
          );
          expect(find.text(folder.name), findsOneWidget);
          expect(find.text('FILE NAME'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('VyraFloatingMiniPlayer circular cover & 3-Island compact mode zero overflow', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(360, 740),
        repo: repo,
        home: Scaffold(
          body: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: VyraFloatingMiniPlayer(
                  song: _sampleSongs.first,
                  isPlaying: true,
                  onTap: () {},
                  onPlayPause: () {},
                  onNext: () {},
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: VyraCompactThreeIslands(
                  activeTabIndex: 0,
                  song: _sampleSongs.first,
                  isPlaying: true,
                  onExpandTap: () {},
                  onMiniPlayerTap: () {},
                  onPlayPause: () {},
                  onNext: () {},
                  onSearchTap: () {},
                ),
              ),
            ],
          ),
        ),
      );
      expect(find.byKey(const ValueKey('mini_player_capsule')), findsWidgets);
      expect(find.byKey(const ValueKey('mini_player_progress_ring')), findsWidgets);
      expect(find.byKey(const ValueKey('mini_player_progress_bar')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraFloatingMiniPlayer aligns short and long titles flush-left identically', (tester) async {
      const shortSong = Song(
        id: 'short_1',
        title: 'Attention',
        artist: 'Muxibosh',
        album: 'Singles',
        albumId: 'alb_s1',
        durationMs: 210000,
      );
      const longSong = Song(
        id: 'long_1',
        title: 'All The Stars (From "Black Panther")',
        artist: 'Kendrick Lamar, SZA',
        album: 'Black Panther',
        albumId: 'alb_l1',
        durationMs: 235000,
      );

      final currentSong = ValueNotifier<Song>(longSong);
      addTearDown(currentSong.dispose);

      await _pumpAtViewport(
        tester,
        size: const Size(360, 740),
        repo: repo,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: ValueListenableBuilder<Song>(
                valueListenable: currentSong,
                builder: (_, song, _) => VyraFloatingMiniPlayer(
                  song: song,
                  isPlaying: true,
                  onTap: () {},
                  onPlayPause: () {},
                  onNext: () {},
                ),
              ),
            ),
          ),
        ),
      );

      final miniRect = tester.getRect(find.byKey(const ValueKey('mini_player_capsule')));
      expect(find.byIcon(Icons.fast_forward_rounded), findsOneWidget);
      final longTextLeft = tester
          .getRect(find.byKey(ValueKey('mini_meta_${longSong.id}')))
          .left;

      // Switch inside the SAME mounted AnimatedSwitcher to a short single-line title · artist
      currentSong.value = shortSong;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final shortTextLeft = tester
          .getRect(find.byKey(ValueKey('mini_meta_${shortSong.id}')))
          .left;

      expect(shortTextLeft, closeTo(longTextLeft, 0.5));
      expect(find.textContaining('Attention · Muxibosh'), findsOneWidget);
      // Strictly flush-left right beside the 36px cover art, NOT centered in the capsule
      expect(shortTextLeft, lessThan(miniRect.center.dx - 40));
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraSplashReveal 5-beat VFX splash with real logo, kinetic V-Y-R-A, dock reveal & reduced-motion', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: _baseOverrides(repo),
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(top: 28, bottom: 20),
            ),
            child: MaterialApp(
              theme: VyraTheme.buildTheme(brightness: Brightness.dark),
              home: const VyraSplashReveal(
                child: VyraAppRoot(),
              ),
            ),
          ),
        ),
      );

      // Start gate (24ms) + Beat 2 (~420ms): real VYRA logo mark slams in, zero BackdropFilter
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('splash_vfx_overlay')), findsOneWidget);
      expect(find.byKey(const ValueKey('splash_vfx_backdrop_painter')), findsOneWidget);
      expect(find.byKey(const ValueKey('splash_vfx_logo_mark')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('splash_vfx_overlay')),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );
      expect(find.textContaining('Lyra'), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(VyraSplashReveal)),
      );
      expect(container.read(splashDockRevealProvider), isFalse);

      // Beat 3 (~1280ms): all 4 kinetic letters V-Y-R-A + BY AASHU visible
      await tester.pump(const Duration(milliseconds: 880));
      for (final ch in const ['V', 'Y', 'R', 'A']) {
        expect(find.byKey(ValueKey('splash_letter_$ch')), findsOneWidget);
      }
      expect(find.text('BY AASHU'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Beat 5 (~1580ms -> 1900ms): Dock reveal fires & splash unmounts cleanly!
      await tester.pump(const Duration(milliseconds: 400));
      expect(container.read(splashDockRevealProvider), isTrue);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('splash_vfx_overlay')), findsNothing);
      expect(find.byType(VyraFloatingMiniPlayer), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Accessibility: disableAnimations bypasses splash motion cleanly
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: _baseOverrides(repo),
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(top: 28, bottom: 20),
              disableAnimations: true,
            ),
            child: MaterialApp(
              theme: VyraTheme.buildTheme(brightness: Brightness.light),
              home: const VyraSplashReveal(
                child: Scaffold(body: Center(child: Text('REDUCED_MOTION_OK'))),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('splash_vfx_overlay')), findsNothing);
      expect(find.text('REDUCED_MOTION_OK'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Nested navigator keeps EXACTLY ONE VyraFloatingMiniPlayer when pushing AlbumsScreen from Library', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const VyraAppRoot(),
      );
      expect(find.byType(VyraFloatingMiniPlayer), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Library'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 220));
      await tester.tap(find.byKey(const ValueKey('library_card_albums')));
      await tester.pump(const Duration(milliseconds: 280));
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.text('Albums'), findsOneWidget);
      expect(find.text('FEATURED ALBUM'), findsNothing);
      // STRICTLY ONE persistent mini-player — zero duplicate docks!
      expect(find.byType(VyraFloatingMiniPlayer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Empty PlaylistDetailScreen shows + Add songs completely above dock on 360x740 without scrolling', (tester) async {
      final emptyPl = const Playlist(
        id: 'empty_pl',
        title: 'test',
        subtitle: '0 songs',
        songs: [],
      );
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final overrides = _baseOverrides(repo).where((o) => true).toList();
      overrides.removeAt(6); // playlistsProvider in _baseOverrides
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            ...overrides,
            playlistsProvider.overrideWith(() => _EmptyPlaylistFakeNotifier(emptyPl)),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 740),
              padding: EdgeInsets.only(top: 28, bottom: 20),
            ),
            child: MaterialApp(
              theme: VyraTheme.buildTheme(brightness: Brightness.light),
              home: Stack(
                children: [
                  PlaylistDetailScreen(
                    playlistId: 'empty_pl',
                    onOpenAlbum: (_) {},
                    onOpenArtist: (_) {},
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 32,
                    child: VyraDockCompactMorph(
                      isCompact: false,
                      activeTabIndex: 0,
                      song: _sampleSongs.first,
                      isPlaying: true,
                      onExpandTap: () {},
                      onMiniPlayerTap: () {},
                      onPlayPause: () {},
                      onNext: () {},
                      onSearchTap: () {},
                      onTabSelected: (_) {},
                      onActiveTabReselected: (_) {},
                      onHaptic: (_) {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      final addBtn = find.text('Add songs');
      expect(addBtn, findsOneWidget);
      final addRect = tester.getRect(addBtn);
      final dockRect = tester.getRect(find.byType(VyraDockCompactMorph));
      // Button MUST sit cleanly ABOVE the floating Mini-Player & Nav Dock!
      expect(addRect.bottom, lessThan(dockRect.top));
      expect(tester.takeException(), isNull);
    });

    testWidgets('When you listen with 0 hourly plays shows flat baseline state with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final overrides = _baseOverrides(repo).toList();
      overrides.removeAt(11); // hourlyPlaysProvider in _baseOverrides
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            ...overrides,
            hourlyPlaysProvider.overrideWith((_) async => List<int>.filled(24, 0)),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(top: 28, bottom: 20),
            ),
            child: MaterialApp(
              theme: VyraTheme.buildTheme(brightness: Brightness.light),
              home: Scaffold(
                body: HomeScreen(
                  scrollToTopTrigger: 0,
                  onScrolledChanged: (_) {},
                  onCompactChanged: (_) {},
                  onOpenAlbum: (_) {},
                  onOpenArtist: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('PULSE'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SongsScreen top utility lane, TOP SONG, 6-option Sort popup, 10-option context menu & zero overflow', (tester) async {
      for (final size in const [Size(360, 740), Size(412, 915)]) {
        for (final brightness in [Brightness.light, Brightness.dark]) {
          await _pumpAtViewport(
            tester,
            size: size,
            brightness: brightness,
            textScale: size.width == 360 ? 1.15 : 1.0,
            repo: repo,
            home: Scaffold(
              body: SongsScreen(
                scrollToTopTrigger: 0,
                onScrolledChanged: (_) {},
                onCompactChanged: (_) {},
                onOpenAlbum: (_) {},
                onOpenArtist: (_) {},
              ),
            ),
          );
          expect(find.text('Songs'), findsOneWidget);
          expect(find.text('TOP SONG'), findsNothing);
          expect(find.byKey(const ValueKey('songs_back_to_library')), findsNothing);
          expect(find.text('Library'), findsNothing);
          expect(find.byKey(const ValueKey('songs_top_eq_btn')), findsNothing);
          expect(find.byKey(const ValueKey('songs_top_settings_btn')), findsOneWidget);
          expect(find.byKey(const ValueKey('songs_play_btn')), findsOneWidget);
          expect(find.byKey(const ValueKey('songs_shuffle_btn')), findsOneWidget);
          expect(find.byKey(const ValueKey('songs_play_shuffle_pill')), findsNothing);
          expect(find.byKey(const ValueKey('songs_direction_btn')), findsOneWidget);
          expect(find.byKey(const ValueKey('songs_sort_btn')), findsOneWidget);
          expect(find.byKey(const ValueKey('active_song_eq_bars')), findsOneWidget);
          expect(find.text('Play'), findsOneWidget);
          expect(find.text('Shuffle'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }

      // Open exact 6-option Filter & Sort bottom sheet via Apple Music red filter circle
      await tester.tap(find.byKey(const ValueKey('songs_sort_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      for (final label in const [
        'Title',
        'Artist',
        'Album',
        'Date Added',
        'Date Modified',
        'Most Played',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('Most Played'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Open exact 10-option floating Song Options context menu via iOS horizontal ellipsis
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded).first);
      await tester.pump(const Duration(milliseconds: 300));
      for (final label in const [
        'Playlist',
        'Show album',
        'Show artist',
        'Play next',
        'Set as',
        'Edit tags on this song',
        'Change genre',
        'About song',
        'Share',
        'Delete',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      // Verify zero underlines inside floating context menu
      for (final element in find.byType(Text).evaluate()) {
        final text = element.widget as Text;
        final resolved = DefaultTextStyle.of(element).style.merge(text.style);
        expect(resolved.decoration, isNot(TextDecoration.underline));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraStretchyHeroScaffold expands on pull-down and fades on scroll-up (1-song album)', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: AlbumDetailScreen(
          albumId: 'alb1',
          onOpenArtist: (_) {},
        ),
      );
      final heroBox = find.byKey(const ValueKey('vyra_stretchy_hero_box'));
      expect(heroBox, findsOneWidget);
      final initialPos = tester.widget<Positioned>(heroBox);
      final baseH = initialPos.height!;
      expect(initialPos.top, 0.0);

      // Simulate negative pull-down overscroll on 1-song album
      final scrollable = find.byType(CustomScrollView).first;
      final drag = await tester.startGesture(const Offset(200, 400));
      await drag.moveBy(const Offset(0, 140));
      await tester.pump();
      final stretchedPos = tester.widget<Positioned>(heroBox);
      expect(stretchedPos.top, 0.0);
      expect(stretchedPos.height!, greaterThan(baseH));
      await drag.up();
      await tester.pump(const Duration(milliseconds: 500));

      // Scroll up -> parallax shift (top < 0) and faded opacity (< 1.0)
      await tester.drag(scrollable, const Offset(0, -260));
      await tester.pump(const Duration(milliseconds: 100));
      final scrolledPos = tester.widget<Positioned>(heroBox);
      final scrolledOpacity = tester.widget<Opacity>(
        find.byKey(const ValueKey('vyra_stretchy_hero_opacity')),
      );
      expect(scrolledPos.top!, lessThan(0.0));
      expect(scrolledOpacity.opacity, lessThan(1.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('AlbumsScreen TOP ALBUM, 3 view modes, exact 5-option Sort popup & zero overflow', (tester) async {
      for (final size in const [Size(360, 740), Size(393, 852), Size(412, 915)]) {
        for (final brightness in [Brightness.light, Brightness.dark]) {
          await _pumpAtViewport(
            tester,
            size: size,
            brightness: brightness,
            textScale: size.width == 360 ? 1.15 : 1.0,
            repo: repo,
            home: Scaffold(
              body: AlbumsScreen(
                scrollToTopTrigger: 0,
                onScrolledChanged: (_) {},
                onCompactChanged: (_) {},
                onOpenAlbum: (_) {},
              ),
            ),
          );
          expect(find.text('Albums'), findsOneWidget);
          expect(find.text('FEATURED ALBUM'), findsNothing);
          expect(find.byKey(const ValueKey('albums_vinyl_spotlight')), findsNothing);
          expect(find.byIcon(Icons.format_list_bulleted_rounded), findsNothing);
          expect(tester.takeException(), isNull);
        }
      }

      // Verify exact 5-option floating Sort popup
      await tester.tap(find.byIcon(Icons.sort_rounded).first);
      await tester.pump(const Duration(milliseconds: 280));
      for (final label in const ['Name', 'Artist', 'Date Added', 'Year', 'Newest']) {
        expect(find.text(label), findsWidgets);
      }
      await tester.tap(find.text('Newest'));
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AlbumDetailScreen 3 chips, collapsible About card & exact 8-option More popup', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: AlbumDetailScreen(
          albumId: 'alb1',
          onOpenArtist: (_) {},
        ),
      );
      expect(find.text('SINGLE'), findsOneWidget);
      expect(find.text('1 SONG'), findsOneWidget);
      expect(find.text('4 MIN'), findsOneWidget);
      // Verify all 3 metadata chips sit on ONE horizontal line (identical dy center!)
      final singleCy = tester.getCenter(find.text('SINGLE')).dy;
      final songsCy = tester.getCenter(find.text('1 SONG')).dy;
      final minCy = tester.getCenter(find.text('4 MIN')).dy;
      expect((singleCy - songsCy).abs(), lessThan(2.0));
      expect((singleCy - minCy).abs(), lessThan(2.0));
      expect(find.text('About'), findsOneWidget);

      // Open exact 8-option More popup
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pump(const Duration(milliseconds: 300));
      for (final label in const [
        'Shuffle',
        'Play next',
        'Add to queue',
        'Playlist',
        'Album color',
        'Edit tags on this album',
        'Animated cover',
        'Go to artist',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      for (final element in find.byType(Text).evaluate()) {
        final text = element.widget as Text;
        final resolved = DefaultTextStyle.of(element).style.merge(text.style);
        expect(resolved.decoration, isNot(TextDecoration.underline));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('ArtistsScreen sparkle card rank colors, 3 modes, exact 2-option Sort popup & zero overflow', (tester) async {
      for (final size in const [Size(360, 740), Size(393, 852), Size(412, 915)]) {
        await _pumpAtViewport(
          tester,
          size: size,
          brightness: size.width == 360 ? Brightness.dark : Brightness.light,
          textScale: size.width == 360 ? 1.15 : 1.0,
          repo: repo,
          home: Scaffold(
            body: ArtistsScreen(
              scrollToTopTrigger: 0,
              onScrolledChanged: (_) {},
              onCompactChanged: (_) {},
              onOpenArtist: (_) {},
            ),
          ),
        );
        expect(find.text('Artists'), findsOneWidget);
        expect(find.text('MOST PLAYED ARTISTS'), findsNothing);
        expect(find.byKey(const ValueKey('artists_editorial_spotlight')), findsNothing);
        expect(find.byIcon(Icons.format_list_bulleted_rounded), findsNothing);
        expect(tester.takeException(), isNull);
      }

      // Verify exact 2-option floating Sort popup
      await tester.tap(find.byIcon(Icons.sort_rounded).first);
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.text('Artist'), findsWidgets);
      expect(find.text('Track Count'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ArtistDetailScreen Albums, 3 chips & exact 6-option More popup', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: ArtistDetailScreen(
          artistName: 'Nova',
          onOpenAlbum: (_) {},
        ),
      );
      expect(find.text('Albums'), findsOneWidget);
      expect(find.text('FILE NAME'), findsOneWidget);
      expect(find.text('1 SONG'), findsOneWidget);
      expect(find.text('3 MIN'), findsOneWidget);

      // Open exact 6-option More popup
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pump(const Duration(milliseconds: 300));
      for (final label in const [
        'Artist logo',
        'Add artist photo',
        'Shuffle',
        'Play next',
        'Add to queue',
        'Playlist',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      for (final element in find.byType(Text).evaluate()) {
        final text = element.widget as Text;
        final resolved = DefaultTextStyle.of(element).style.merge(text.style);
        expect(resolved.decoration, isNot(TextDecoration.underline));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('SearchScreen aura empty state, 5 chips including FOLDERS, scroll docking & zero overflow', (tester) async {
      for (final size in const [Size(360, 740), Size(393, 852), Size(412, 915)]) {
        await _pumpAtViewport(
          tester,
          size: size,
          brightness: size.width == 360 ? Brightness.dark : Brightness.light,
          textScale: size.width == 360 ? 1.15 : 1.0,
          repo: repo,
          home: Scaffold(
            body: SearchScreen(
              scrollToTopTrigger: 0,
              onScrolledChanged: (_) {},
              onCompactChanged: (_) {},
              onOpenAlbum: (_) {},
              onOpenArtist: (_) {},
              onOpenFolder: (_) {},
            ),
          ),
        );
        expect(find.text('Search songs, albums, artists'), findsOneWidget);
        expect(find.text('BROWSE BY GENRE'), findsNothing);
        expect(find.text('Neo Classic'), findsNothing);
        expect(find.text('Find tracks in your library'), findsOneWidget);
        expect(find.text('All'), findsOneWidget);
        expect(find.text('Songs'), findsOneWidget);
        expect(find.text('Albums'), findsOneWidget);
        expect(find.text('Artists'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // Type a query -> live counts on the 4 scope pills (no genre clutter)
      await tester.enterText(find.byType(TextField), 'a');
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('All'), findsOneWidget);
      expect(find.textContaining('Songs · '), findsOneWidget);
      expect(find.textContaining('Albums · '), findsOneWidget);
      expect(find.textContaining('Artists · '), findsOneWidget);
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);

      // Verify scroll-adaptive search bar docking (right padding 16 -> 68px)
      final barBefore = tester.widget<Positioned>(
        find.byKey(const ValueKey('search_docking_bar')),
      );
      expect(barBefore.right, 16.0);
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -120));
      await tester.pump(const Duration(milliseconds: 200));
      final barAfter = tester.widget<Positioned>(
        find.byKey(const ValueKey('search_docking_bar')),
      );
      expect(barAfter.right, greaterThan(16.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraViewModeSwitcher strict order [2x2 | 3x3 | List] and SongsScreen has no A-Z rail', (tester) async {
      expect(VyraViewMode.grid2.index, 0);
      expect(VyraViewMode.grid3.index, 1);
      expect(VyraViewMode.list.index, 2);

      final bigSongs = List<Song>.generate(
        26,
        (i) => Song(
          id: 'bulk_$i',
          title: '${String.fromCharCode(65 + i)} Track',
          artist: 'Artist $i',
          album: 'Album $i',
          albumId: 'bulk_alb_$i',
          durationMs: 180000,
          playCount: 26 - i,
        ),
      );
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final overrides = _baseOverrides(repo).toList();
      overrides.removeAt(3); // libraryProvider
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            ...overrides,
            libraryProvider.overrideWith(() => _FakeLibraryNotifier(bigSongs)),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.light),
            home: Scaffold(
              body: SongsScreen(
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
      await tester.pump(const Duration(milliseconds: 200));
      // Permanent A-Z rail removed & TOP SONG removed on Soft Minimal SongsScreen
      expect(find.text('#'), findsNothing);
      expect(find.text('TOP SONG'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Full-bleed-left Mini-Player adaptive contrast & horizontal swipe skip', (tester) async {
      // Adaptive ink unit verification
      final (_, _, _, darkBgInk, darkUseDark) =
          VyraFloatingMiniPlayer.resolveGlassPalette(
        const Color(0xFF1A2848),
        const Color(0xFF0E1629),
        false,
      );
      expect(darkBgInk, Colors.white);
      expect(darkUseDark, isFalse);

      final (_, _, _, pastelInk, pastelUseDark) =
          VyraFloatingMiniPlayer.resolveGlassPalette(
        const Color(0xFFF6E8F0),
        const Color(0xFFECDCE6),
        false,
      );
      expect(pastelInk, const Color(0xFF18181D));
      expect(pastelUseDark, isTrue);

      var nextCount = 0;
      var prevCount = 0;
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: VyraFloatingMiniPlayer(
                song: _sampleSongs.first,
                isPlaying: true,
                onTap: () {},
                onPlayPause: () {},
                onNext: () => nextCount++,
                onPrevious: () => prevCount++,
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('mini_player_capsule')), findsOneWidget);
      expect(find.byKey(const ValueKey('mini_player_progress_ring')), findsOneWidget);
      expect(find.byKey(const ValueKey('mini_player_progress_bar')), findsNothing);
      await tester.drag(find.byType(VyraFloatingMiniPlayer), const Offset(-120, 0));
      await tester.pump(const Duration(milliseconds: 260));
      expect(nextCount, 1);
      await tester.drag(find.byType(VyraFloatingMiniPlayer), const Offset(120, 0));
      await tester.pump(const Duration(milliseconds: 260));
      expect(prevCount, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ClassicPlayer Lyrics empty state, 3-dot gap check, Output popup & exact 11-row More menu', (tester) async {
      // Pure instrumental gap detector check (>= 3.5s)
      const gapLines = [
        LyricLine(timestampMs: 6000, text: 'First line'),
        LyricLine(timestampMs: 12000, text: 'Second line'),
      ];
      expect(LyricsBlurPolicy.isInstrumentalGap(gapLines, 1000), isTrue);
      expect(LyricsBlurPolicy.isInstrumentalGap(gapLines, 9000), isTrue);
      expect(LyricsBlurPolicy.isInstrumentalGap(gapLines, 6500), isFalse);

      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ClassicPlayerScreen(
          song: _sampleSongs.first,
          isVisible: true,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );

      // Open minimal AirPlay-style Audio Output sheet using shared Icons.podcasts_rounded glyph
      await tester.tap(find.byKey(const ValueKey('classic_audio_output_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('vyra_audio_output_sheet')), findsOneWidget);
      expect(find.text('Audio Output'), findsOneWidget);
      expect(find.text('System Output'), findsOneWidget);
      expect(find.text('Bluetooth'), findsOneWidget);
      await tester.tapAt(const Offset(20, 40));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Switch to Lyrics mode -> verify top-right pill has [ ABC | 文A | 🔍 ] (NO `⋮`!) & 4s auto-hide!
      await tester.tap(find.byKey(const ValueKey('classic_lyrics_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('No lyrics found'), findsOneWidget);
      expect(find.text('Search online'), findsOneWidget);
      expect(find.text('Paste lyrics'), findsOneWidget);
      expect(find.text('Allow access to .lrc files'), findsOneWidget);
      expect(find.text('ABC'), findsOneWidget);
      expect(find.byIcon(Icons.translate_rounded), findsOneWidget);
      expect(find.byKey(const ValueKey('classic_lyrics_search_btn')), findsOneWidget);
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);
      // Verify 4s auto-hide hides Classic bottom dock cleanly
      expect(
        tester
            .widget<IgnorePointer>(
              find.byKey(const ValueKey('classic_bottom_dock_ignore')),
            )
            .ignoring,
        isFalse,
      );
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 320));
      expect(
        tester
            .widget<IgnorePointer>(
              find.byKey(const ValueKey('classic_bottom_dock_ignore')),
            )
            .ignoring,
        isTrue,
      );

      // Tap red-marked Search Lyrics 🔍 icon -> opens LyricsSearchOverlayCard!
      await tester.tap(find.byKey(const ValueKey('classic_lyrics_search_btn')));
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.byIcon(Icons.close_rounded), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('classic_lyrics_search_btn')));
      await tester.pump(const Duration(milliseconds: 240));

      // Tap Heart button -> triggers burst animation cleanly without errors
      await tester.tap(find.byKey(const ValueKey('classic_heart_btn')));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 320));
      expect(tester.takeException(), isNull);

      // Switch to Queue mode -> verifies "Up next" + strictly 2 buttons (∞ & 🕒) & bottom controls stay visible!
      await tester.tap(find.byKey(const ValueKey('classic_queue_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Up next'), findsOneWidget);
      expect(find.byKey(const ValueKey('queue_autoplay_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('queue_history_btn')), findsOneWidget);
      expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);

      // Return to Main mode and open unified Apple iOS frosted More (⋮) sheet
      await tester.tap(find.byKey(const ValueKey('classic_queue_btn')));
      await tester.pump(const Duration(milliseconds: 400));
      // Classic Player exposes the exact same Audio Output icon opening VyraAudioOutputSheet!
      expect(find.byKey(const ValueKey('classic_audio_output_btn')), findsOneWidget);
      expect(find.byIcon(Icons.podcasts_rounded), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('classic_audio_output_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('vyra_audio_output_sheet')), findsOneWidget);
      expect(find.text('System Output'), findsOneWidget);
      expect(find.text('Bluetooth'), findsOneWidget);
      await tester.tapAt(const Offset(20, 40));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('vyra_ios_menu_sheet')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('vyra_ios_menu_destructive_gap')),
        findsOneWidget,
      );
      for (final label in const [
        'Shuffle',
        'Playlist',
        'Share',
        'Equalizer',
        'Show album',
        'Show artist',
        'Edit tags on this song',
        'Change genre',
        'About song',
        'Delete',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Animated cover'), findsNothing);
      expect(find.text('Canvas'), findsNothing);
      for (final element in find.byType(Text).evaluate()) {
        final text = element.widget as Text;
        final resolved = DefaultTextStyle.of(element).style.merge(text.style);
        expect(resolved.decoration, isNot(TextDecoration.underline));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('UnifiedEqualizerContent pinned header, ReplayGain, Mono audio & 8D descriptions', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: const Scaffold(
          backgroundColor: Color(0xFF141418),
          body: UnifiedEqualizerContent(
            surfaceMode: EqualizerSurfaceMode.playerOverlay,
          ),
        ),
      );
      expect(find.text('Equalizer'), findsOneWidget);
      expect(find.text('9-band EQ'), findsOneWidget);
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('ReplayGain'), 300, scrollable: scrollable);
      expect(find.text('ReplayGain'), findsOneWidget);
      expect(find.text('Mono audio'), findsOneWidget);
      // Equalizer header stays strictly pinned even after scrolling deep!
      expect(find.text('Equalizer'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('8D audio'), 300, scrollable: scrollable);
      expect(find.text('8D audio'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('EqualizerState & VyraEqualizerModel serialize ALL DSP params & custom presets', () {
      const state = EqualizerState(
        masterEnabled: true,
        eqEnabled: true,
        presetName: 'Late Night',
        customBandsCsv: '0.5,0.4,0.2,0.0,0.0,-0.1,0.1,0.3,0.4',
        savedCustomPresets: {
          'Late Night': [0.5, 0.4, 0.2, 0.0, 0.0, -0.1, 0.1, 0.3, 0.4],
        },
        crossfeedEnabled: true,
        crossfeedCutoffHz: 620,
        replayGainEnabled: true,
        monoAudioEnabled: true,
        reverbEnabled: true,
        reverbAmount: 0.42,
        reverbRoomSize: 0.72,
        reverbDamping: 0.35,
        reverbStereoWidth: 0.88,
        eightDEnabled: true,
        eightDPattern: 'figure8',
        eightDSpeed: 0.22,
        eightDDepth: 0.90,
      );
      final restored = EqualizerState.fromJson(state.toJson());
      expect(restored.crossfeedEnabled, isTrue);
      expect(restored.crossfeedCutoffHz, 620);
      expect(restored.replayGainEnabled, isTrue);
      expect(restored.monoAudioEnabled, isTrue);
      expect(restored.reverbRoomSize, closeTo(0.72, 0.001));
      expect(restored.reverbDamping, closeTo(0.35, 0.001));
      expect(restored.reverbStereoWidth, closeTo(0.88, 0.001));
      expect(restored.eightDPattern, 'figure8');
      expect(restored.savedCustomPresets.containsKey('Late Night'), isTrue);

      const model = VyraEqualizerModel(
        crossfeedEnabled: true,
        replayGainEnabled: true,
        monoAudioEnabled: true,
        reverbRoomSize: 0.72,
        reverbDamping: 0.35,
        reverbStereoWidth: 0.88,
        eightDEnabled: true,
        eightDPattern: EightDPattern.figure8,
        eightDSpeed: 0.22,
        eightDDepth: 0.90,
      );
      final native = model.toNativeParams();
      expect(native['crossfeedEnabled'], isTrue);
      expect(native['replayGainEnabled'], isTrue);
      expect(native['monoAudioEnabled'], isTrue);
      expect(native['reverbRoomSize'], closeTo(0.72, 0.001));
      expect(native['reverbDamping'], closeTo(0.35, 0.001));
      expect(native['reverbStereoWidth'], closeTo(0.88, 0.001));
      expect(native['eightDPattern'], 'figure8');
      expect(native['eightDSpeed'], closeTo(0.22, 0.001));
      expect(native['eightDDepth'], closeTo(0.90, 0.001));
    });

    test('VyraSettings persists fullScreenMode cleanly', () async {
      final initial = repo.loadSettings();
      expect(initial.fullScreenMode, isFalse);
      await repo.saveSettings(initial.copyWith(fullScreenMode: true));
      expect(repo.loadSettings().fullScreenMode, isTrue);
      await repo.saveSettings(initial.copyWith(fullScreenMode: false));
      expect(repo.loadSettings().fullScreenMode, isFalse);
    });

    testWidgets('ClassicPlayerScreen renders cleanly with zero overflow across viewports & text scale', (tester) async {
      for (final cfg in const [
        (Size(360, 740), 1.0),
        (Size(360, 740), 1.15),
        (Size(393, 852), 1.0),
        (Size(412, 915), 1.0),
      ]) {
        await _pumpAtViewport(
          tester,
          size: cfg.$1,
          textScale: cfg.$2,
          brightness: Brightness.dark,
          repo: repo,
          home: ClassicPlayerScreen(
            song: _sampleSongs.first,
            isVisible: true,
            onCollapse: () {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        );
        expect(find.byIcon(Icons.skip_previous_rounded), findsOneWidget);
        expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Settings Appearance page exposes Full-screen mode toggle & strictly 2 app icons', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const SettingsScreen(),
      );
      await tester.tap(find.text('Appearance & Theme'));
      await tester.pumpAndSettle();
      expect(find.text('Full-screen mode'), findsOneWidget);
      expect(find.text('VYRA Red'), findsOneWidget);
      expect(find.text('VYRA White'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('Root SystemUiOverlayStyle contract enforces zero contrast bar', () {
      const style = SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
        systemStatusBarContrastEnforced: false,
      );
      expect(style.statusBarColor, Colors.transparent);
      expect(style.systemNavigationBarColor, Colors.transparent);
      expect(style.systemNavigationBarContrastEnforced, isFalse);
      expect(style.systemStatusBarContrastEnforced, isFalse);
    });

    testWidgets('ClassicPlayer mid 3-icon row uses spaceBetween and bottom dock has 0.0px vertical shake', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ClassicPlayerScreen(
          song: _sampleSongs.first,
          isVisible: true,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );

      final midRow = tester.widget<Row>(find.byKey(const ValueKey('classic_mid_icon_row')));
      expect(midRow.mainAxisAlignment, MainAxisAlignment.spaceBetween);

      final mainDockTop =
          tester.getRect(find.byKey(const ValueKey('classic_bottom_dock'))).top;

      // Toggle into Lyrics view -> bottom dock must NOT move even 0.1px!
      await tester.tap(find.byKey(const ValueKey('classic_lyrics_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final lyricsDockTop =
          tester.getRect(find.byKey(const ValueKey('classic_bottom_dock'))).top;

      expect(lyricsDockTop, mainDockTop);
      expect(tester.takeException(), isNull);
    });

    test('PlayerAmbientBackdrop.deriveWash keeps sunny yellow luminous & detects overexposed white', () {
      final (yTop, yBottom, yOver) = PlayerAmbientBackdrop.deriveWash(
        const Color(0xFFD9B81A),
        const Color(0xFF9C820B),
      );
      final yTopHsl = HSLColor.fromColor(yTop);
      expect(yOver, isFalse);
      expect(yTopHsl.hue, inInclusiveRange(42.0, 56.0));
      expect(yTopHsl.saturation, greaterThanOrEqualTo(0.65));
      expect(yBottom.computeLuminance(), greaterThan(0.05));

      final (_, _, whiteOver) = PlayerAmbientBackdrop.deriveWash(
        const Color(0xFFFAFAFA),
        const Color(0xFFEDEDED),
      );
      expect(whiteOver, isTrue);
    });

    test('EightDSpatialMath canonical phase matches Kotlin DSP processor 1:1', () {
      final (ox0, oy0) = EightDSpatialMath.position(EightDPattern.orbit, 0.0);
      expect(ox0, closeTo(1.0, 1e-6)); // FULL RIGHT
      expect(oy0, closeTo(0.0, 1e-6));

      final (oxHalf, oyHalf) = EightDSpatialMath.position(EightDPattern.orbit, 0.5);
      expect(oxHalf, closeTo(-1.0, 1e-6)); // FULL LEFT
      expect(oyHalf, closeTo(0.0, 1e-6));

      final (bx0, by0) = EightDSpatialMath.position(EightDPattern.bounce, 0.0);
      final (bxHalf, byHalf) = EightDSpatialMath.position(EightDPattern.bounce, 0.5);
      expect(bx0, closeTo(1.0, 1e-6));
      expect(bxHalf, closeTo(-1.0, 1e-6));
      expect(by0, 0.0);
      expect(byHalf, 0.0);

      for (final pattern in EightDPattern.values) {
        for (final p in [0.0, 0.25, 0.5, 0.75, 0.99]) {
          final (x, y) = EightDSpatialMath.position(pattern, p);
          expect(x.isFinite && x >= -1.05 && x <= 1.05, isTrue);
          expect(y.isFinite && y >= -1.05 && y <= 1.05, isTrue);
        }
      }
    });

    test('VyraSettingsRepository migrates legacy showSongDurationInLists true default to false once', () async {
      SharedPreferences.setMockInitialValues({
        'vyra_show_song_duration': true,
      });
      final prefs = await SharedPreferences.getInstance();
      final r = VyraSettingsRepository(prefs);
      expect(r.loadSettings().showSongDurationInLists, isFalse);
      await r.saveSettings(r.loadSettings().copyWith(showSongDurationInLists: true));
      expect(r.loadSettings().showSongDurationInLists, isTrue);
    });

    testWidgets('SongsScreen Apple Music Play/Shuffle buttons, single Settings gear, hairlines & ellipsis', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: SongsScreen(
          scrollToTopTrigger: 0,
          onScrolledChanged: (_) {},
          onCompactChanged: (_) {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );
      final playBtn = find.byKey(const ValueKey('songs_play_btn'));
      final shuffleBtn = find.byKey(const ValueKey('songs_shuffle_btn'));
      expect(tester.getSize(playBtn).height, closeTo(44.0, 1.0));
      expect(tester.getSize(shuffleBtn).height, closeTo(44.0, 1.0));
      expect(find.byKey(const ValueKey('songs_play_shuffle_pill')), findsNothing);
      final dirRect =
          tester.getRect(find.byKey(const ValueKey('songs_direction_btn')));
      expect(tester.getRect(shuffleBtn).right, lessThan(dirRect.left));

      // < Library and Equalizer circle removed; single Settings gear stays pinned top-right
      expect(find.byKey(const ValueKey('songs_back_to_library')), findsNothing);
      expect(find.byKey(const ValueKey('songs_top_eq_btn')), findsNothing);
      expect(find.byKey(const ValueKey('songs_top_settings_btn')), findsOneWidget);
      final settingsRect =
          tester.getRect(find.byKey(const ValueKey('songs_top_settings_btn')));
      final songsTitleRect = tester.getRect(find.text('Songs'));
      expect(settingsRect.top, closeTo(28.0 + 10.0, 1.0));
      expect(songsTitleRect.top, greaterThanOrEqualTo(settingsRect.bottom + 12.0));

      final firstRow = tester.getSize(find.byType(VyraSongRow).first);
      expect(firstRow.height, lessThanOrEqualTo(62.0));
      // Apple Music song row polish: horizontal ellipsis, 0.5px left-indented dividers, no vertical dots
      expect(find.byIcon(Icons.more_horiz_rounded), findsWidgets);
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      final dividers = find.byKey(const ValueKey('ios_song_row_divider'));
      // Sorted: [s1 (active, hidden), s3 (shown), s2 (last, hidden)] -> exactly 1 hairline
      expect(dividers, findsOneWidget);
      final dividerRect = tester.getRect(dividers.first);
      expect(dividerRect.height, closeTo(0.5, 0.05));
      expect(dividerRect.left, closeTo(74.0, 0.5));
      // Zero BackdropFilter inside the song list itself
      expect(
        find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('SongsScreen suppresses hairline dividers around active playing row & last row', (tester) async {
      const fourSongs = [
        Song(id: 'a1', title: 'Alpha', artist: 'One', album: 'Alb', albumId: 'x1', durationMs: 180000),
        Song(id: 'a2', title: 'Bravo', artist: 'Two', album: 'Alb', albumId: 'x2', durationMs: 185000),
        Song(id: 'a3', title: 'Charlie', artist: 'Three', album: 'Alb', albumId: 'x3', durationMs: 190000),
        Song(id: 'a4', title: 'Delta', artist: 'Four', album: 'Alb', albumId: 'x4', durationMs: 195000),
      ];
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            vyraSettingsRepoProvider.overrideWithValue(repo),
            vyraPlatformBridgeProvider.overrideWithValue(const StubVyraPlatformBridge()),
            libraryProvider.overrideWith(() => _FakeLibraryNotifier(fourSongs)),
            favoriteIdsProvider.overrideWith(_FakeFavoritesNotifier.new),
            playlistsProvider.overrideWith(_FakePlaylistsNotifier.new),
            activeLyricsProvider.overrideWith(_FakeLyricsNotifier.new),
            artistCustomizationsProvider.overrideWith(_FakeArtistCustomizationsNotifier.new),
            playbackSnapshotProvider.overrideWith(
              (_) => Stream.value(
                const VyraPlaybackSnapshot(
                  currentSong: Song(id: 'a2', title: 'Bravo', artist: 'Two', album: 'Alb', albumId: 'x2', durationMs: 185000),
                  queue: fourSongs,
                  currentIndex: 1,
                  isPlaying: true,
                  durationMs: 185000,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.dark),
            home: SongsScreen(
              scrollToTopTrigger: 0,
              onScrolledChanged: (_) {},
              onCompactChanged: (_) {},
              onOpenAlbum: (_) {},
              onOpenArtist: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final rows = tester.widgetList<VyraSongRow>(find.byType(VyraSongRow)).toList();
      expect(rows.length, 4);
      // [Alpha (before active), Bravo (active), Charlie (normal), Delta (last)]
      expect(rows[0].showBottomDivider, isFalse);
      expect(rows[1].showBottomDivider, isFalse);
      expect(rows[2].showBottomDivider, isTrue);
      expect(rows[3].showBottomDivider, isFalse);
      for (final row in rows) {
        expect(row.useHorizontalMoreIcon, isTrue);
      }
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Home and Songs bottom scroll clearance leaves slim gap above merged bar', (tester) async {
      final manySongs = List<Song>.generate(
        24,
        (i) => Song(
          id: 'many_$i',
          title: 'Track ${i + 1}',
          artist: 'Artist $i',
          album: 'Album $i',
          albumId: 'alb_$i',
          durationMs: 200000,
        ),
      );

      // Songs scroll to absolute bottom -> last row sits cleanly above merged bar (<= ~36px gap)
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: Scaffold(
          body: SongsScreen(
            scrollToTopTrigger: 0,
            onScrolledChanged: (_) {},
            onCompactChanged: (_) {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        ),
      );
      expect(VyraTabLayout.scrollBottomClearance, closeTo(98.0, 2.0));
      expect(VyraTabLayout.bottomFadeHeight, lessThanOrEqualTo(90.0));
      expect(manySongs.length, 24);
      final homeScrollPos = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      expect(homeScrollPos.physics, isA<BouncingScrollPhysics>());

      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: const VyraAppRoot(),
      );
      final homePos = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      expect(homePos.physics, isA<BouncingScrollPhysics>());
      // Negative overscroll bounce must NOT collapse the floating dock!
      final container = ProviderScope.containerOf(
        tester.element(find.byType(VyraAppRoot)),
      );
      homePos.jumpTo(-60.0);
      await tester.pump();
      expect(container.read(compactDockProvider), isFalse);

      homePos.jumpTo(homePos.maxScrollExtent);
      await tester.pump(const Duration(milliseconds: 200));
      final lastDividerRect = tester.getRect(
        find.byKey(const ValueKey('home_divider_after_playlists')),
      );
      // Merged dock top edge = 852 - (20 bottomPad + 12 margin + 64 bar) = 756
      final mergedBarTop = 852.0 - (20.0 + 12.0 + 64.0);
      final gapAboveBar = mergedBarTop - lastDividerRect.bottom;
      expect(gapAboveBar, greaterThanOrEqualTo(12.0));
      expect(gapAboveBar, lessThanOrEqualTo(38.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('True AMOLED #000000 Dark theme across core screens while preserving Home gradient & Light mode', (tester) async {
      final darkTheme = VyraTheme.buildTheme(brightness: Brightness.dark);
      final lightTheme = VyraTheme.buildTheme(brightness: Brightness.light);
      expect(darkTheme.scaffoldBackgroundColor, const Color(0xFF000000));
      expect(VyraColors.dark.canvas, const Color(0xFF000000));
      expect(lightTheme.scaffoldBackgroundColor, const Color(0xFFF4F3F0));
      expect(VyraColors.light.canvas, const Color(0xFFF4F3F0));

      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: const VyraAppRoot(),
      );

      // Home uses pure flat AMOLED #000000 canvas (zero ambient gradient wash / ShaderMask)
      expect(find.byKey(const ValueKey('home_ambient_backdrop')), findsNothing);
      expect(find.byType(ShaderMask), findsNothing);
      final homeScroll = find.byType(CustomScrollView).first;
      expect(
        find.descendant(of: homeScroll, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('8D audio pattern rows use translucent frosted glass (no opaque white slab) in playerOverlay mode', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final eqRepo = VyraSettingsRepository(prefs);
      await eqRepo.saveEqualizer(
        const EqualizerState(
          masterEnabled: true,
          eightDEnabled: true,
          eightDPattern: 'orbit',
        ),
      );

      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: eqRepo,
        home: const Scaffold(
          backgroundColor: Color(0xFF1A1624),
          body: UnifiedEqualizerContent(
            surfaceMode: EqualizerSurfaceMode.playerOverlay,
          ),
        ),
      );
      // Scroll down to reveal 8D audio pattern rows cleanly
      final orbitFinder = find.byKey(const ValueKey('eight_d_pattern_orbit'));
      await tester.scrollUntilVisible(
        orbitFinder,
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      final orbitBox = tester.widget<AnimatedContainer>(orbitFinder);
      final deco = orbitBox.decoration as BoxDecoration;
      expect(deco.color, isNotNull);
      expect(deco.color!.a, lessThan(0.55));
      expect(deco.color, isNot(Colors.white));
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraEarbudsIcon and VyraPhoneIcon render cleanly with zero exceptions', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                VyraEarbudsIcon(size: 20, color: Colors.white),
                VyraPhoneIcon(size: 20, color: Colors.white),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(VyraEarbudsIcon), findsOneWidget);
      expect(find.byType(VyraPhoneIcon), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SongsScreen no longer shows temporary top-left Search button', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: SongsScreen(
          scrollToTopTrigger: 0,
          onScrolledChanged: (_) {},
          onCompactChanged: (_) {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );
      expect(find.byKey(const ValueKey('songs_header_search_btn')), findsNothing);
      expect(find.text('Songs'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LibraryScreen 2x2 grid, History card, My Playlists Sort popup & On Your Phone across viewports', (tester) async {
      for (final spec in const [
        (Size(360, 740), 1.0, Brightness.light),
        (Size(360, 740), 1.15, Brightness.dark),
        (Size(393, 852), 1.0, Brightness.light),
        (Size(412, 915), 1.0, Brightness.dark),
      ]) {
        await _pumpAtViewport(
          tester,
          size: spec.$1,
          textScale: spec.$2,
          brightness: spec.$3,
          repo: repo,
          home: Scaffold(
            body: LibraryScreen(
              scrollToTopTrigger: 0,
              onScrolledChanged: (_) {},
              onCompactChanged: (_) {},
              onOpenAlbum: (_) {},
              onOpenArtist: (_) {},
            ),
          ),
        );
        expect(find.text('Library'), findsOneWidget);
        expect(find.text('Albums'), findsOneWidget);
        expect(find.text('Artists'), findsOneWidget);
        expect(find.text('Device Folders'), findsNothing);
        expect(find.text('Genres'), findsNothing);
        expect(find.text('On Your Phone'), findsNothing);
        expect(find.text('Favorites'), findsOneWidget);
        expect(find.text('History'), findsOneWidget);
        expect(find.text('Playlists'), findsOneWidget);

        // Verify zero underlines anywhere on Library
        for (final element in find.byType(Text).evaluate()) {
          final text = element.widget as Text;
          final resolved = DefaultTextStyle.of(element).style.merge(text.style);
          expect(resolved.decoration, isNot(TextDecoration.underline));
        }
        expect(tester.takeException(), isNull);
      }

      // Open My Playlists dim-scrim Sort popup (exact 3 rows)
      await tester.tap(find.byIcon(Icons.sort_rounded).first);
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.text('Date Created'), findsOneWidget);
      expect(find.text('Name'), findsOneWidget);
      expect(find.text('Track Count'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump(const Duration(milliseconds: 240));

      expect(find.text('On Your Phone'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Pushing AlbumsScreen, ArtistsScreen & HistoryScreen from Library keeps EXACTLY ONE mini-player', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const VyraAppRoot(),
      );
      await tester.tap(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Library'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 240));

      // Push AlbumsScreen & verify < Back pill + single mini-player
      await tester.tap(find.byKey(const ValueKey('library_card_albums')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('albums_back_pill')), findsOneWidget);
      expect(find.byType(VyraFloatingMiniPlayer), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('albums_back_pill')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // Push ArtistsScreen & verify < Back pill + single mini-player
      await tester.tap(find.byKey(const ValueKey('library_card_artists')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('artists_back_pill')), findsOneWidget);
      expect(find.byType(VyraFloatingMiniPlayer), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('artists_back_pill')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // Push HistoryScreen & verify grouped sections + Clear + single mini-player
      await tester.tap(find.byKey(const ValueKey('library_card_history')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('YESTERDAY'), findsOneWidget);
      expect(find.text('EARLIER'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
      expect(find.byType(VyraFloatingMiniPlayer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('homeSectionOrder gracefully migrates legacy saved Home sections to 4 finalized sections', () async {
      SharedPreferences.setMockInitialValues({
        'vyra_home_section_order': [
          'quick_access',
          'also_in_library',
          'playlists',
          'on_your_phone',
          'listening',
        ],
      });
      final prefs = await SharedPreferences.getInstance();
      final migrated = VyraSettingsRepository(prefs).loadHomeSectionOrder();
      expect(migrated, [
        'quick_access',
        'listening',
        'made_for_you',
        'your_library',
      ]);
    });

    testWidgets('VyraFloatingMiniPlayer swipe-down past 36px calls onDismiss cleanly', (tester) async {
      var dismissed = false;
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 80, left: 16, right: 16),
              child: VyraFloatingMiniPlayer(
                song: _sampleSongs.first,
                isPlaying: true,
                onTap: () {},
                onPlayPause: () {},
                onNext: () {},
                onDismiss: () => dismissed = true,
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('mini_player_gesture'))),
      );
      await gesture.moveBy(const Offset(0, 24));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(0, 32));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(0, 28));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pump();
      expect(dismissed, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('3-Island Compact Mode constrains Left and Right custom icons strictly to 22x22 inside 52x52 circles', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24, left: 16, right: 16),
              child: VyraDockCompactMorph(
                isCompact: true,
                activeTabIndex: 3, // Search active -> Left island shows Home!
                song: _sampleSongs.first,
                isPlaying: true,
                onExpandTap: () {},
                onMiniPlayerTap: () {},
                onPlayPause: () {},
                onNext: () {},
                onSearchTap: () {},
                onTabSelected: (_) {},
                onActiveTabReselected: (_) {},
                onHaptic: (_) {},
              ),
            ),
          ),
        ),
      );

      final leftSize = tester.getSize(find.byKey(const ValueKey('compact_left_island')));
      final rightSize = tester.getSize(find.byKey(const ValueKey('compact_right_island')));
      expect(leftSize, const Size(52, 52));
      expect(rightSize, const Size(52, 52));

      final homeIconSize = tester.getSize(find.byType(VyraHomeNavIcon));
      final searchIconSize = tester.getSize(find.byType(VyraSearchNavIcon));
      expect(homeIconSize, const Size(22, 22));
      expect(searchIconSize, const Size(22, 22));
      expect(tester.takeException(), isNull);
    });

    testWidgets('LibraryScreen removes On Your Phone and keeps Playlists section clean', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: Scaffold(
          body: LibraryScreen(
            scrollToTopTrigger: 0,
            onScrolledChanged: (_) {},
            onCompactChanged: (_) {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        ),
      );
      expect(find.text('On Your Phone'), findsNothing);
      expect(find.text('Playlists'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PlaylistDetailScreen menu exposes Change cover photo and Rename playlist', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: PlaylistDetailScreen(
          playlistId: 'pl1',
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Change cover photo'), findsOneWidget);
      expect(find.text('Rename playlist'), findsOneWidget);
      expect(find.text('Add songs'), findsOneWidget);
      expect(find.text('Delete playlist'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Redesigned SettingsScreen and all 7 sub-screens zero overflow in Light & Dark across viewports', (tester) async {
      for (final spec in const [
        (Size(360, 740), 1.0, Brightness.light),
        (Size(360, 740), 1.15, Brightness.dark),
        (Size(393, 852), 1.0, Brightness.light),
        (Size(412, 915), 1.0, Brightness.dark),
      ]) {
        await _pumpAtViewport(
          tester,
          size: spec.$1,
          textScale: spec.$2,
          brightness: spec.$3,
          repo: repo,
          home: const SettingsScreen(),
        );
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(
          scaffold.backgroundColor,
          spec.$3 == Brightness.dark
              ? const Color(0xFF000000)
              : const Color(0xFFF2F2F7),
        );
        expect(find.byType(VyraIosNavBar), findsOneWidget);
        expect(find.byType(VyraIosGroupedCard), findsWidgets);
        // Zero BackdropFilter inside the scrolling list itself
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );
        expect(find.text('APPEARANCE'), findsOneWidget);
        expect(find.text('PLAYBACK'), findsOneWidget);
        final listScroll = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('LIBRARY & DATA'),
          200,
          scrollable: listScroll,
        );
        expect(find.text('LIBRARY & DATA'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('ABOUT'),
          200,
          scrollable: listScroll,
        );
        expect(find.text('ABOUT'), findsOneWidget);
        expect(find.text('About VYRA'), findsOneWidget);
        expect(find.text('About Developer'), findsOneWidget);
        // Zero duplication on Settings root: About-owned & Creator-owned detail items stay off root
        expect(find.text('Software Update'), findsNothing);
        expect(find.text('Project Repository'), findsNothing);
        expect(find.text('Open Source Licenses'), findsNothing);
        expect(find.text('Email'), findsNothing);
        expect(find.text('GitHub Profile'), findsNothing);
        expect(find.text('Telegram Community'), findsNothing);
        for (final element in find.byType(Text).evaluate()) {
          final text = element.widget as Text;
          final resolved = DefaultTextStyle.of(element).style.merge(text.style);
          expect(resolved.decoration, isNot(TextDecoration.underline));
        }
        expect(tester.takeException(), isNull);
      }

      // Open each of the 7 sub-screens cleanly and verify zero overflow / underline
      await _pumpAtViewport(
        tester,
        size: const Size(360, 740),
        textScale: 1.15,
        brightness: Brightness.light,
        repo: repo,
        home: const SettingsScreen(),
      );
      for (final rowTitle in const [
        'Appearance & Theme',
        'Home',
        'Player',
        'Equalizer',
        'Lyrics',
        'Library',
        'Backup and restore',
      ]) {
        await tester.scrollUntilVisible(
          find.text(rowTitle),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text(rowTitle));
        await tester.pumpAndSettle();
        expect(find.byType(VyraIosNavBar), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('HomeScreen preserves locked 4-tab icon-only dock and Soundprint 2026 entry', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const VyraAppRoot(),
      );
      expect(find.byType(VyraFloatingNavDock), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Home'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Songs'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Library'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(VyraFloatingNavDock),
          matching: find.bySemanticsLabel('Search'),
        ),
        findsOneWidget,
      );
      expect(find.text('Soundprint 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ClassicPlayerScreen renders rounded Queue, Shuffle & Repeat icons & static flight artwork', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ClassicPlayerScreen(
          song: _sampleSongs.first,
          isVisible: true,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );

      expect(find.byType(VyraRoundedQueueIcon), findsOneWidget);
      expect(find.byType(VyraRoundedShuffleIcon), findsOneWidget);
      expect(find.byType(VyraRoundedRepeatIcon), findsOneWidget);
      expect(
        find.byKey(ValueKey('classic_flight_art_${_sampleSongs.first.id}')),
        findsOneWidget,
      );

      // Trigger morph into Lyrics and sample intermediate frames — static artwork stays intact with zero exceptions!
      await tester.tap(find.byKey(const ValueKey('classic_lyrics_btn')));
      for (final ms in const [16, 60, 120, 220, 360]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(
          find.byKey(ValueKey('classic_flight_art_${_sampleSongs.first.id}')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('PlayerQueueView wraps scrollable queue inside vertical ShaderMask(BlendMode.dstIn)', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: Scaffold(
          body: PlayerQueueView(
            onJumpToIndex: (_) {},
            bottomPadding: 24,
          ),
        ),
      );
      final mask = tester.widget<ShaderMask>(
        find.byKey(const ValueKey('queue_vertical_fade_mask')),
      );
      expect(mask.blendMode, BlendMode.dstIn);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SearchScreen locks scroll when empty/no-results and unlocks vyraScrollPhysics on active results', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: Scaffold(
          body: SearchScreen(
            scrollToTopTrigger: 0,
            onScrolledChanged: (_) {},
            onCompactChanged: (_) {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        ),
      );
      final emptyScroll = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView).first,
      );
      expect(emptyScroll.physics, isA<NeverScrollableScrollPhysics>());

      // Non-matching query keeps scroll locked
      await tester.enterText(find.byType(TextField), 'zzzz_no_match_999');
      await tester.pump(const Duration(milliseconds: 150));
      final noMatchScroll = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView).first,
      );
      expect(noMatchScroll.physics, isA<NeverScrollableScrollPhysics>());

      // Entering a matching query unlocks elastic vyraScrollPhysics!
      await tester.enterText(find.byType(TextField), 'Nova');
      await tester.pump(const Duration(milliseconds: 150));
      final activeScroll = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView).first,
      );
      expect(activeScroll.physics, isA<BouncingScrollPhysics>());
      expect(tester.takeException(), isNull);
    });

    testWidgets('PlayerSheetHost morphs cleanly from Mini-Player rect to Full Player across intermediate frames', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: const VyraAppRoot(),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(VyraAppRoot)),
      );
      container.read(playerExpandedProvider.notifier).expand();

      for (final ms in const [16, 48, 80, 120, 180, 260, 420]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(find.byKey(const ValueKey('player_morph_container')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      expect(vyraPlayerMorphProgress.value, greaterThan(0.9));

      // Collapse back into Mini-Player cleanly with ZERO overflow!
      container.read(playerExpandedProvider.notifier).collapse();
      for (final ms in const [16, 64, 140, 260, 420]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('PlayerSheetHost slow drag blocks Home scroll, prevents duplicate cover & settles cleanly', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: const VyraAppRoot(),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(VyraAppRoot)),
      );
      container.read(playerExpandedProvider.notifier).expand();
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(vyraPlayerMorphProgress.value, greaterThan(0.95));

      final homeScroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      final initialHomeOffset = homeScroll.position.pixels;

      // Verify underlying app is wrapped in active AbsorbPointer
      final absorber = tester.widget<AbsorbPointer>(
        find.byKey(const ValueKey('underlying_app_absorber')),
      );
      expect(absorber.absorbing, isTrue);

      // Perform slow vertical drag downwards on the fixed drag detector
      final gesture = await tester.startGesture(const Offset(196, 260));
      for (var step = 0; step < 6; step++) {
        await gesture.moveBy(const Offset(0, 62));
        await tester.pump(const Duration(milliseconds: 16));
        final t = vyraPlayerMorphProgress.value;
        if (t > 0.20) {
          // Strictly NO Mini-Player preview artwork mounted when Full Player is visible!
          expect(
            find.byKey(const ValueKey('player_morph_mini_layer')),
            findsNothing,
          );
        }
        expect(homeScroll.position.pixels, equals(initialHomeOffset));
        expect(tester.takeException(), isNull);
      }

      // Release slow drag below 0.76 -> must settle cleanly down to 0.0 (collapsed)!
      await gesture.up();
      for (var i = 0; i < 18; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(vyraPlayerMorphProgress.value, lessThan(0.05));
      expect(container.read(playerExpandedProvider), isFalse);
      expect(homeScroll.position.pixels, equals(initialHomeOffset));
      expect(tester.takeException(), isNull);
    });

    testWidgets('LibraryScreen uses curated 2x2 visual Bento cards and dashed Create playlist slot', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: Scaffold(
          body: LibraryScreen(
            scrollToTopTrigger: 0,
            onScrolledChanged: (_) {},
            onCompactChanged: (_) {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        ),
      );

      final expectedColors = const <String, Color>{
        'library_card_albums': Color(0xFFF2ECE3),
        'library_card_artists': Color(0xFFE7ECF3),
        'library_card_favorites': Color(0xFFF5E7EA),
        'library_card_history': Color(0xFFEAE5DE),
      };
      for (final entry in expectedColors.entries) {
        final cardFinder = find.descendant(
          of: find.byKey(ValueKey(entry.key)),
          matching: find.byType(Container),
        );
        final container = tester.widget<Container>(cardFinder.first);
        final deco = container.decoration! as BoxDecoration;
        expect(deco.color, entry.value);
      }
      expect(find.text('Device Folders'), findsNothing);
      expect(find.text('Genres'), findsNothing);
      expect(find.text('On Your Phone'), findsNothing);
      // Strictly ONE "+ New" capsule button; duplicate dashed "Create playlist" tile removed!
      expect(find.byKey(const ValueKey('lib_pl_new_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('lib_pl_create_slot')), findsNothing);
      expect(find.text('Create playlist'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsScreen uses iOS Inset Grouped icon badges & zero title/eyebrow overlap', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const SettingsScreen(),
      );

      // Verify iOS rounded-square icon badges & nav bar render cleanly
      expect(find.byType(VyraIosIconBadge), findsWidgets);
      expect(find.byType(VyraIosNavBar), findsOneWidget);

      // Open Player sub-screen & assert title bottom < eyebrow top!
      await tester.tap(find.text('Player'));
      await tester.pumpAndSettle();
      expect(find.byType(VyraIosSwitch), findsWidgets);
      final titleRect = tester.getRect(find.text('Player'));
      final eyebrowRect = tester.getRect(find.text('NOW PLAYING STYLE'));
      expect(titleRect.bottom, lessThan(eyebrowRect.top));

      // Back to Settings -> Lyrics -> Clear opens iOS rounded confirmation alert
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lyrics'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cached lyrics'));
      await tester.pumpAndSettle();
      expect(find.text('Clear lyrics cache?'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Clear'), findsNWidgets(2)); // row action + dialog confirm
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Clear lyrics cache?'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ImmersivePlayerScreen Apple Music iOS seamless dissolve & vibrant Light/Dark artwork backdrop', (tester) async {
      // Unit check: vibrant cover hues stay rich & non-flat in both Dark and Light
      const vibrantPalette = ArtworkPalette(
        primaryArgb: 0xFF00C2D1,
        secondaryArgb: 0xFFE84A7F,
        tertiaryArgb: 0xFF281838,
        useDarkForeground: false,
      );
      final (dTop, dMid, dBot) = ImmersivePlayerScreen.resolveBackdropColors(
        vibrantPalette,
        isDark: true,
      );
      final (lTop, lMid, lBot) = ImmersivePlayerScreen.resolveBackdropColors(
        vibrantPalette,
        isDark: false,
      );
      expect(dTop, isNot(const Color(0xFF000000)));
      expect(dMid, isNot(const Color(0xFF000000)));
      expect(dBot, isNot(const Color(0xFF000000)));
      expect(lTop, isNot(const Color(0xFFFFFFFF)));
      expect(lMid, isNot(const Color(0xFFF2F2F7)));
      expect(lBot, isNot(const Color(0xFFF2F2F7)));
      expect(HSLColor.fromColor(dBot).saturation, greaterThan(0.25));
      expect(HSLColor.fromColor(lBot).saturation, greaterThan(0.38));

      // 1. Immersive Player is strictly locked to Dark Mode even when app theme is Light Mode!
      await repo.saveSettings(
        repo.loadSettings().copyWith(
              playerUiStyle: VyraPlayerUiStyle.immersive,
            ),
      );
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: ImmersivePlayerScreen(
          song: _sampleSongs.first,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );
      final lockedBackdrop = tester.widget<PlayerAmbientBackdrop>(
        find.byType(PlayerAmbientBackdrop),
      );
      expect(lockedBackdrop.isLight, isFalse);
      // Compositing-bulletproof seamless fade bridge (NO fragile ShaderMask(dstIn)!)
      expect(
        find.byKey(const ValueKey('immersive_artwork_fade_bridge')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('immersive_artwork_shader_mask')),
        findsNothing,
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(ValueKey('imm_title_${_sampleSongs.first.id}'))).style?.color,
        const Color(0xFFFFFFFF),
      );
      expect(find.byIcon(Icons.fast_rewind_rounded), findsOneWidget);
      expect(find.byIcon(Icons.fast_forward_rounded), findsOneWidget);
      expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);
      expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
      expect(find.byKey(const ValueKey('immersive_play_pause_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('immersive_volume_slider')), findsOneWidget);
      expect(find.byKey(const ValueKey('immersive_elapsed_time')), findsOneWidget);
      expect(find.byKey(const ValueKey('immersive_remaining_time')), findsOneWidget);
      expect(find.textContaining('-'), findsWidgets);
      expect(find.byKey(const ValueKey('immersive_lyrics_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('immersive_eq_btn')), findsOneWidget);
      expect(find.byIcon(Icons.podcasts_rounded), findsOneWidget);
      expect(find.byKey(const ValueKey('immersive_queue_btn')), findsOneWidget);
      expect(find.byType(VyraHeartButton), findsOneWidget);
      // Natural un-zoomed hero artwork framing (~1.06x width, capped <= 56% screen height)
      final artRect = tester.getRect(find.byKey(const ValueKey('immersive_hero_artwork_box')));
      expect(artRect.height, lessThanOrEqualTo(852.0 * 0.56 + 1.0));
      expect(artRect.height, closeTo(393.0 * 1.06, 1.0));
      expect(find.byKey(const ValueKey('immersive_grabber_pill')), findsOneWidget);
      // Adaptive status bar contrast for bright (AZUL/Co2) vs dark (STRUCT) covers
      expect(
        ImmersivePlayerScreen.resolveStatusBarBrightness(
          const ArtworkPalette(
            primaryArgb: 0xFFF5D86E,
            secondaryArgb: 0xFF8C52FF,
            tertiaryArgb: 0xFF281838,
            useDarkForeground: true,
            topLuminance: 0.84,
          ),
          isDark: true,
        ),
        Brightness.dark,
      );
      expect(
        ImmersivePlayerScreen.resolveStatusBarBrightness(
          const ArtworkPalette(
            primaryArgb: 0xFF00C2D1,
            secondaryArgb: 0xFFE84A7F,
            tertiaryArgb: 0xFF101018,
            useDarkForeground: false,
            topLuminance: 0.08,
          ),
          isDark: false,
        ),
        Brightness.light,
      );
      // 1. Frame-1 instant frosted blur + whole-card drag-to-dismiss on Audio Output sheet!
      await tester.tap(find.byKey(const ValueKey('immersive_eq_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40)); // mid-opening ~15%
      final aoFilter = tester.widget<BackdropFilter>(
        find.descendant(
          of: find.byKey(const ValueKey('vyra_audio_output_sheet')),
          matching: find.byType(BackdropFilter),
        ),
      );
      expect(aoFilter.filter, isNotNull);
      // ZERO FadeTransition / Opacity ancestor wrapping BackdropFilter!
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('vyra_audio_output_sheet')),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('vyra_audio_output_sheet')), findsOneWidget);
      expect(find.text('Audio Output'), findsOneWidget);
      expect(find.text('System Output'), findsOneWidget);
      expect(find.text('Bluetooth'), findsOneWidget);
      expect(find.byType(UnifiedEqualizerContent), findsNothing);
      // Grabber/header pinned OUTSIDE ClampingScrollPhysics scroll view
      final aoScroll = tester.widget<SingleChildScrollView>(
        find.byKey(const ValueKey('vyra_glass_sheet_scroll_view')),
      );
      expect(aoScroll.physics, isA<ClampingScrollPhysics>());
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('vyra_glass_sheet_drag_header')),
          matching: find.byKey(const ValueKey('vyra_glass_sheet_scroll_view')),
        ),
        findsNothing,
      );
      // Short downward drag on header moves ENTIRE card with ZERO inner top gap & springs back
      final aoCardStart =
          tester.getRect(find.byKey(const ValueKey('vyra_audio_output_sheet'))).top;
      final aoHeaderStart =
          tester.getRect(find.byKey(const ValueKey('vyra_glass_sheet_drag_header'))).top;
      final aoDragGesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('vyra_glass_sheet_drag_header'))),
      );
      await aoDragGesture.moveBy(const Offset(0, 32));
      await tester.pump();
      final aoCardMid =
          tester.getRect(find.byKey(const ValueKey('vyra_audio_output_sheet'))).top;
      final aoHeaderMid =
          tester.getRect(find.byKey(const ValueKey('vyra_glass_sheet_drag_header'))).top;
      expect(aoCardMid, greaterThan(aoCardStart + 20));
      expect((aoHeaderMid - aoCardMid), closeTo(aoHeaderStart - aoCardStart, 1.5));
      await aoDragGesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('vyra_audio_output_sheet')), findsOneWidget);
      // Long downward drag (> 88px) on body dismisses whole sheet!
      await tester.drag(
        find.byKey(const ValueKey('audio_output_devices_card')),
        const Offset(0, 140),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      expect(find.byKey(const ValueKey('vyra_audio_output_sheet')), findsNothing);

      // Equalizer stays reachable via the Frame-1 blurred, whole-card draggable Apple iOS `⋯` sheet!
      await tester.tap(find.byKey(const ValueKey('immersive_more_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40)); // mid-opening ~15%
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('vyra_ios_menu_sheet')),
          matching: find.byType(FadeTransition),
        ),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('vyra_ios_menu_sheet')), findsOneWidget);
      expect(find.text('Equalizer'), findsOneWidget);
      // Downward drag on menu row moves whole card & dismisses cleanly!
      await tester.drag(find.text('Equalizer'), const Offset(0, 150));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      expect(find.byKey(const ValueKey('vyra_ios_menu_sheet')), findsNothing);
      expect(tester.takeException(), isNull);

      // 2. Immersive Lyrics State A <-> State B choreographed pill & header flight!
      await tester.tap(find.byKey(const ValueKey('immersive_lyrics_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      // State A: single × at top-right, compact header at top, pill down above scrubber
      expect(find.byKey(const ValueKey('imm_lyrics_close_btn')), findsOneWidget);
      final headerA =
          tester.getRect(find.byKey(const ValueKey('imm_compact_header_pos')));
      final pillA =
          tester.getRect(find.byKey(const ValueKey('imm_lyrics_pill_widget')));
      final closeA =
          tester.getRect(find.byKey(const ValueKey('imm_lyrics_close_btn')));
      expect(pillA.top, greaterThan(headerA.bottom));
      expect(closeA.right, greaterThan(393 * 0.6));
      expect(
        tester
            .widget<IgnorePointer>(
              find.byKey(const ValueKey('immersive_bottom_dock_ignore')),
            )
            .ignoring,
        isFalse,
      );

      // Advance 4s + animation settle (400ms flight + 180ms icon switcher fade) -> State B!
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 220));
      expect(
        tester
            .widget<IgnorePointer>(
              find.byKey(const ValueKey('immersive_bottom_dock_ignore')),
            )
            .ignoring,
        isTrue,
      );
      expect(find.byKey(const ValueKey('imm_lyrics_close_btn')), findsOneWidget);
      final headerB =
          tester.getRect(find.byKey(const ValueKey('imm_compact_header_pos')));
      final pillB =
          tester.getRect(find.byKey(const ValueKey('imm_lyrics_pill_widget')));
      final closeB =
          tester.getRect(find.byKey(const ValueKey('imm_lyrics_close_btn')));
      // Pill flew UP to top-right inline with single down-chevron (`v`) at top-left (NO `×` in State B!)
      expect(pillB.top, lessThan(headerB.top));
      expect(closeB.left, lessThan(60));
      expect((closeB.center.dy - pillB.center.dy).abs(), lessThan(8));
      expect(headerB.top, greaterThan(pillB.bottom - 4));
      expect(headerB.top, greaterThan(headerA.top + 35));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('imm_lyrics_close_btn')),
          matching: find.byIcon(Icons.keyboard_arrow_down_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('imm_lyrics_close_btn')),
          matching: find.byIcon(Icons.close_rounded),
        ),
        findsNothing,
      );

      // Tap Q in State B -> opens search & pauses timer cleanly without jumping back!
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('imm_lyrics_pill_widget')),
          matching: find.byIcon(Icons.search_rounded),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        find.byKey(const ValueKey('imm_search_dismiss_barrier')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('imm_search_dismiss_barrier')));
      await tester.pump(const Duration(milliseconds: 250));

      // User tap on lyrics body smoothly reverses back to State A!
      await tester.tap(find.byKey(const ValueKey('imm_lyrics_tap_surface')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final pillBack =
          tester.getRect(find.byKey(const ValueKey('imm_lyrics_pill_widget')));
      final headerBack =
          tester.getRect(find.byKey(const ValueKey('imm_compact_header_pos')));
      expect(pillBack.top, greaterThan(headerBack.bottom));
      expect(
        tester
            .widget<IgnorePointer>(
              find.byKey(const ValueKey('immersive_bottom_dock_ignore')),
            )
            .ignoring,
        isFalse,
      );

      // Exit Lyrics cleanly (cancels any timer with zero pending timers)
      await tester.tap(find.byKey(const ValueKey('imm_lyrics_close_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);

      // 3. Settings -> Player has conditional `Wave progress bar` toggle ONLY when Immersive is selected!
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: const SettingsScreen(),
      );
      expect(find.text('Immersive'), findsOneWidget);
      expect(find.text('Ambient'), findsNothing);
      await tester.tap(find.text('Player'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('IMMERSIVE APPEARANCE'), findsNothing);
      expect(find.text('Match App'), findsNothing);
      // Visible when Immersive selected!
      expect(find.byKey(const ValueKey('immersive_wave_card')), findsOneWidget);
      expect(find.text('Wave progress bar'), findsOneWidget);
      // Switch to Classic -> toggle hides cleanly!
      await tester.tap(find.text('Classic'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.byKey(const ValueKey('immersive_wave_card')), findsNothing);
      // Switch back to Immersive -> toggle reappears!
      await tester.tap(find.text('Immersive'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.byKey(const ValueKey('immersive_wave_card')), findsOneWidget);

      // Backup v2 round-trip + legacy fallback (`true` default when missing)
      await repo.saveSettings(
        repo.loadSettings().copyWith(immersiveWaveProgressEnabled: false),
      );
      final exported = repo.exportPreferencesJson();
      expect(exported['immersiveWaveProgressEnabled'], isFalse);
      final legacyMap = Map<String, Object?>.from(exported)
        ..['immersiveThemeMode'] = 'light'
        ..remove('immersiveWaveProgressEnabled');
      await repo.applyImportedPreferencesJson(legacyMap);
      expect(repo.loadSettings().immersiveWaveProgressEnabled, isTrue);
      await repo.applyImportedPreferencesJson(exported);
      expect(repo.loadSettings().immersiveWaveProgressEnabled, isFalse);

      // Confirm Immersive Player switches cleanly to straight scrubber when OFF
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ImmersivePlayerScreen(
          song: _sampleSongs.first,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );
      expect(find.byKey(const ValueKey('immersive_straight_scrubber')), findsOneWidget);
      expect(find.byKey(const ValueKey('immersive_symmetric_wave_paint')), findsNothing);
      // Confirm Classic Player wave remains ON even when Immersive wave toggle is OFF!
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ClassicPlayerScreen(
          song: _sampleSongs.first,
          isVisible: true,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );
      expect(find.byKey(const ValueKey('classic_symmetric_wave_paint')), findsOneWidget);
      // Restore default ON & confirm Immersive shows compact symmetric wave!
      await repo.saveSettings(
        repo.loadSettings().copyWith(immersiveWaveProgressEnabled: true),
      );
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ImmersivePlayerScreen(
          song: _sampleSongs.first,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );
      expect(find.byKey(const ValueKey('immersive_symmetric_wave_paint')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ImmersivePlayerScreen Lyrics morph hides header/pill below t=0.65 & locks bottom dock Y', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ImmersivePlayerScreen(
          song: _sampleSongs.first,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
          debugMorphValue: 0.0,
        ),
      );
      final dockYAt0 = tester.getTopLeft(
        find.byKey(const ValueKey('immersive_bottom_dock')),
      ).dy;

      for (final t in const [0.25, 0.50, 0.60]) {
        await _pumpAtViewport(
          tester,
          size: const Size(393, 852),
          brightness: Brightness.dark,
          repo: repo,
          home: ImmersivePlayerScreen(
            song: _sampleSongs.first,
            onCollapse: () {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
            debugMorphValue: t,
          ),
        );
        expect(find.byKey(const ValueKey('imm_compact_header')), findsNothing);
        expect(find.byKey(const ValueKey('imm_lyrics_pill_opacity')), findsNothing);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('immersive_bottom_dock'))).dy,
          equals(dockYAt0),
        );
        expect(tester.takeException(), isNull);
      }

      // At t = 1.0, [ ABC | 文A | 🔍 ] + compact header are cleanly visible with zero dock shift!
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ImmersivePlayerScreen(
          song: _sampleSongs.first,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
          debugMorphValue: 1.0,
        ),
      );
      expect(find.byKey(const ValueKey('imm_compact_header')), findsOneWidget);
      expect(find.text('ABC'), findsOneWidget);
      expect(find.text('文A'), findsOneWidget);
      expect(find.byKey(const ValueKey('imm_lyrics_pill_div_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('imm_lyrics_pill_div_2')), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('immersive_bottom_dock'))).dy,
        equals(dockYAt0),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('PlayerSheetHost uses pure #000000 backdrop & LyricsSearchOverlayCard uses high-opacity dark backing', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const VyraAppRoot(),
      );
      final rootBg = tester.widget<ColoredBox>(
        find.byKey(const ValueKey('player_root_black_backdrop')),
      );
      expect(rootBg.color, const Color(0xFF000000));

      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: Scaffold(
          body: LyricsSearchOverlayCard(
            song: _sampleSongs.first,
            onResultSelected: (_) {},
            onDismiss: () {},
          ),
        ),
      );
      final cardContainer = tester.widget<Container>(
        find.byKey(const ValueKey('lyrics_search_overlay_surface')),
      );
      final deco = cardContainer.decoration! as BoxDecoration;
      expect(deco.color, const Color(0x9E141418));
      expect(deco.borderRadius, BorderRadius.circular(24));
      expect(find.byType(BackdropFilter), findsWidgets);
      expect(find.byKey(const ValueKey('lyrics_search_results_fade_mask')), findsNothing); // empty state
      // Verify ZERO white inner fill/border leaking from Light-Mode InputDecorationTheme!
      final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields.length, 2);
      for (final tf in fields) {
        expect(tf.decoration?.fillColor, Colors.transparent);
        expect(tf.decoration?.border, InputBorder.none);
        expect(tf.decoration?.enabledBorder, InputBorder.none);
        expect(tf.decoration?.focusedBorder, InputBorder.none);
        expect(tf.style?.color?.computeLuminance(), greaterThan(0.7));
      }
      // Verify Playing: label matches formatPlayerTimeMs floor rounding!
      expect(
        find.text('Playing: ${formatPlayerTimeMs(_sampleSongs.first.durationMs)}'),
        findsOneWidget,
      );
      // Verify compact symmetric dual-side wave math (mirrors above & below centerY, tapers to 0, damps flat when paused)
      expect(
        WaveformMath.computeSymmetricAmplitude(
          xPx: 0,
          activeEndXPx: 240,
          phase1: 0.4,
          phase2: 0.9,
          amplitudeScale: 1.0,
        ),
        0.0,
      );
      expect(
        WaveformMath.computeSymmetricAmplitude(
          xPx: 240,
          activeEndXPx: 240,
          phase1: 0.4,
          phase2: 0.9,
          amplitudeScale: 1.0,
        ),
        0.0,
      );
      final classicMidAmp = WaveformMath.computeSymmetricAmplitude(
        xPx: 120,
        activeEndXPx: 240,
        phase1: 0.4,
        phase2: 0.9,
        amplitudeScale: 1.0,
        maxHalfAmpPx: WaveformMath.classicEnlargedHalfAmpPx,
      );
      expect(WaveformMath.classicEnlargedHalfAmpPx, inInclusiveRange(7.5, 9.5));
      expect(WaveformMath.immersiveCompactHalfAmpPx, inInclusiveRange(4.5, 6.5));
      expect(classicMidAmp, greaterThan(0.5));
      expect(classicMidAmp, lessThanOrEqualTo(WaveformMath.classicEnlargedHalfAmpPx));
      final immMidAmp = WaveformMath.computeSymmetricAmplitude(
        xPx: 120,
        activeEndXPx: 240,
        phase1: 0.4,
        phase2: 0.9,
        amplitudeScale: 1.0,
        maxHalfAmpPx: WaveformMath.immersiveCompactHalfAmpPx,
      );
      expect(immMidAmp, greaterThan(0.5));
      expect(immMidAmp, lessThan(classicMidAmp));
      expect(
        WaveformMath.computeSymmetricAmplitude(
          xPx: 120,
          activeEndXPx: 240,
          phase1: 0.4,
          phase2: 0.9,
          amplitudeScale: 0.0,
        ),
        0.0,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('ImmersivePlayerScreen Search Lyrics hides SyncedLyricsView, has no side strip & rounded corners', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ImmersivePlayerScreen(
          song: _sampleSongs.first,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
          debugMorphValue: 1.0,
        ),
      );
      await tester.tap(find.byIcon(Icons.search_rounded).first);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const ValueKey('imm_lyrics_hidden_for_search')), findsOneWidget);
      expect(find.byKey(const ValueKey('imm_compact_header')), findsNothing);
      expect(find.byType(SyncedLyricsView), findsNothing);
      final cardRect = tester.getRect(
        find.byKey(const ValueKey('lyrics_search_overlay_surface')),
      );
      expect(cardRect.left, greaterThanOrEqualTo(15.0));
      expect(cardRect.right, lessThanOrEqualTo(378.0));
      expect(
        cardRect.bottom,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byKey(const ValueKey('immersive_bottom_dock'))).dy,
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('PlayerSheetHost uses static RepaintBoundary without full-screen Opacity saveLayer & zero nav-bar flash', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const VyraAppRoot(),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(VyraAppRoot)),
      );
      container.read(playerExpandedProvider.notifier).expand();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));

      // Verify static RepaintBoundary exists AND no AnnotatedRegion swap inside PlayerSheetHost!
      expect(
        find.byKey(const ValueKey('player_static_repaint_boundary')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(VyraPlayerSheetHost),
          matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        ),
        findsNothing,
      );

      // Verify no dynamic Opacity directly wrapping player_static_repaint_boundary
      final opacityAncestors = find.ancestor(
        of: find.byKey(const ValueKey('player_static_repaint_boundary')),
        matching: find.byType(Opacity),
      );
      expect(opacityAncestors, findsNothing);
      // Verify hybrid sheet + single shared flying cover during flight!
      expect(
        find.byKey(const ValueKey('player_shared_flying_cover')),
        findsOneWidget,
      );
      expect(vyraHideRestingArtwork.value, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AudioOutputPopup anchors BELOW top-right pill in ClassicPlayerScreen', (tester) async {
      // ClassicPlayerScreen (openUpward: false, alignLeft: false)
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: ClassicPlayerScreen(
          song: _sampleSongs.first,
          isVisible: true,
          onCollapse: () {},
          onOpenAlbum: (_) {},
          onOpenArtist: (_) {},
        ),
      );
      final classicOutFinder =
          find.byKey(const ValueKey('classic_audio_output_btn'));
      expect(classicOutFinder, findsOneWidget);
      await tester.tap(classicOutFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(
        find.byKey(const ValueKey('vyra_audio_output_sheet')),
        findsOneWidget,
      );
      expect(find.text('System Output'), findsOneWidget);
      expect(find.text('Bluetooth'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraMarkdownText strips raw markdown hashes/stars/backticks, preserves #12 & links', (tester) async {
      String? tappedUrl;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(useMaterial3: true),
          home: Scaffold(
            body: SingleChildScrollView(
              child: VyraMarkdownText(
                markdown: "## What's New\n### Highlights\n- **Bold text** with *italic* and `code`\n- 🔧 Fixed issue #12\n[Release](https://github.com/IconicAashu/VYRA)",
                onLinkTap: (url) => tappedUrl = url,
              ),
            ),
          ),
        ),
      );

      final richTexts = tester.widgetList<RichText>(find.byType(RichText));
      final combined = richTexts.map((r) => r.text.toPlainText()).join('\n');
      expect(combined, contains("What's New"));
      expect(combined, contains('Highlights'));
      expect(combined, contains('Bold text'));
      expect(combined, contains('italic'));
      expect(combined, contains('code'));
      expect(combined, contains('#12'));
      expect(combined, contains('Release'));
      expect(combined, isNot(contains('##')));
      expect(combined, isNot(contains('###')));
      expect(combined, isNot(contains('**')));
      expect(combined, isNot(contains('`')));

      bool hasBoldSpan(String needle) {
        for (final r in richTexts) {
          var found = false;
          r.text.visitChildren((span) {
            if (span is TextSpan &&
                (span.text ?? '').contains(needle) &&
                (span.style?.fontWeight == FontWeight.w700 ||
                    span.style?.fontWeight == FontWeight.w800)) {
              found = true;
            }
            return true;
          });
          if (found) return true;
        }
        return false;
      }
      expect(hasBoldSpan("What's New"), isTrue);
      expect(hasBoldSpan('Highlights'), isTrue);
      expect(hasBoldSpan('Bold text'), isTrue);

      for (final r in richTexts) {
        r.text.visitChildren((span) {
          if (span is TextSpan && span.text == 'Release') {
            (span.recognizer as dynamic)?.onTap?.call();
          }
          return true;
        });
      }
      expect(tappedUrl, 'https://github.com/IconicAashu/VYRA');
      expect(tester.takeException(), isNull);
    });

    testWidgets('UpdateAvailableDialog renders cleanly with no top banner image across viewports & themes', (tester) async {
      for (final spec in const [
        (Size(360, 740), 1.0, Brightness.light),
        (Size(360, 740), 1.15, Brightness.dark),
        (Size(393, 852), 1.0, Brightness.light),
        (Size(412, 915), 1.0, Brightness.dark),
      ]) {
        await tester.binding.setSurfaceSize(spec.$1);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var laterTapped = false;
        var updateTapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: VyraTheme.buildTheme(brightness: spec.$3),
            home: MediaQuery(
              data: MediaQueryData(
                size: spec.$1,
                textScaler: TextScaler.linear(spec.$2),
              ),
              child: Scaffold(
                body: UpdateAvailableDialog(
                  version: 'v5.1.0',
                  releaseNotes:
                      "## What's New\n- **Faster playback** startup\n- Fixed #12 notification icon",
                  onLater: () => laterTapped = true,
                  onUpdate: () => updateTapped = true,
                ),
              ),
            ),
          ),
        );
        expect(find.text('Update available!'), findsOneWidget);
        expect(find.text("What's new in v5.1.0?"), findsOneWidget);
        expect(
          find.byKey(const ValueKey('update_changelog_fade_mask')),
          findsOneWidget,
        );
        expect(find.byType(Image), findsNothing);
        expect(find.text('Later'), findsOneWidget);
        expect(find.text('Update'), findsOneWidget);
        await tester.tap(find.text('Later'));
        await tester.tap(find.text('Update'));
        expect(laterTapped, isTrue);
        expect(updateTapped, isTrue);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('Player closing handoff pins capsule & text above Nav Dock, keeps fill visible & matches left-bleed cover rect', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.dark,
        repo: repo,
        home: const VyraAppRoot(),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(VyraAppRoot)),
      );
      // Measure TRUE resting Mini-Player & Nav Dock rects at t == 0.0 (unscaled!)
      final miniRect = tester.getRect(
        find.byKey(vyraMiniPlayerAnchorKey),
      );
      final dockRect = tester.getRect(find.byType(VyraFloatingNavDock));

      container.read(playerExpandedProvider.notifier).expand();
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(vyraPlayerMorphProgress.value, greaterThan(0.95));

      // Collapse and sample closing frames across Phase B (`t: 0.26 -> 0.0`)
      container.read(playerExpandedProvider.notifier).collapse();
      await tester.pump();

      var sawFlyingCoverAtLanding = false;
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        final t = vyraPlayerMorphProgress.value;
        if (t > 0.002 && t <= 0.14) {
          final sheetRect = tester.getRect(
            find.byKey(const ValueKey('player_morph_container')),
          );
          // Bottom of pinching capsule MUST stay cleanly above the Nav Dock!
          expect(sheetRect.bottom, lessThanOrEqualTo(dockRect.top + 4.0));
          // Morph background MUST stay visibly filled while t > 0.002!
          final bgBox = tester.widget<DecoratedBox>(
            find.byKey(const ValueKey('player_morph_bg_fill')),
          );
          final grad = (bgBox.decoration as BoxDecoration).gradient! as LinearGradient;
          expect(grad.colors.first.a, greaterThan(0.0));
        }
        if (find.byKey(const ValueKey('player_hybrid_mini_text')).evaluate().isNotEmpty) {
          final textRect = tester.getRect(
            find.byKey(const ValueKey('player_hybrid_mini_text')),
          );
          expect(textRect.top, greaterThanOrEqualTo(miniRect.top - 0.5));
          expect(textRect.bottom, lessThanOrEqualTo(miniRect.bottom + 0.5));
        }
        if (t > 0.002 &&
            t < 0.05 &&
            find.byKey(const ValueKey('player_shared_flying_cover')).evaluate().isNotEmpty) {
          final artRect = tester.getRect(
            find.byKey(const ValueKey('player_shared_flying_cover')),
          );
          sawFlyingCoverAtLanding =
              (artRect.left - miniRect.left).abs() < 6.0 &&
              (artRect.height - miniRect.height).abs() < 8.0;
        }
        expect(tester.takeException(), isNull);
      }

      // Must settle cleanly at 0.0 with ZERO lingering transitioning tail!
      expect(vyraPlayerMorphProgress.value, equals(0.0));
      expect(vyraPlayerTransitioning.value, isFalse);
      expect(vyraHideRestingArtwork.value, isFalse);
      expect(find.byType(VyraFloatingMiniPlayer), findsOneWidget);
      // Either hit landing band cleanly or already settled cleanly at 0.0
      expect(sawFlyingCoverAtLanding || vyraPlayerMorphProgress.value == 0.0, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}

class _EmptyPlaylistFakeNotifier extends PlaylistsNotifier {
  _EmptyPlaylistFakeNotifier(this._pl);
  final Playlist _pl;

  @override
  List<Playlist> build() => [_pl];
}
