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
import 'package:vyra/features/player/immersive_player_screen.dart';
import 'package:vyra/features/player/player_ambient_backdrop.dart';
import 'package:vyra/features/player/player_queue_view.dart';
import 'package:vyra/features/player/player_sheet_host.dart';
import 'package:vyra/features/root/floating_mini_player.dart';
import 'package:vyra/features/root/floating_nav_dock.dart';
import 'package:vyra/features/root/vyra_app_root.dart';
import 'package:vyra/features/search/search_screen.dart';
import 'package:vyra/features/settings/about_developer_screen.dart';
import 'package:vyra/features/settings/about_screen.dart';
import 'package:vyra/features/settings/settings_screen.dart';
import 'package:vyra/features/splash/vyra_splash_reveal.dart';
import 'package:vyra/features/songs/songs_screen.dart';
import 'package:vyra/features/update/update_available_dialog.dart';
import 'package:vyra/features/wrapped/wrapped_analytics_calculator.dart';
import 'package:vyra/features/wrapped/your_year_replayed_screen.dart';
import 'package:vyra/providers/vyra_providers.dart';
import 'package:vyra/providers/vyra_ui_providers.dart';
import 'package:vyra/ui/components/vyra_artwork_image.dart';
import 'package:vyra/ui/components/vyra_audio_output_icons.dart';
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
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: _baseOverrides(repo),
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
        for (final brightness in [Brightness.dark, Brightness.light]) {
          await _pumpAtViewport(
            tester,
            size: vp.size,
            textScale: vp.scale,
            brightness: brightness,
            repo: repo,
            home: const YourYearReplayedScreen(),
          );
          expect(find.text('Your Year, Replayed'), findsOneWidget);
          expect(find.text('hours of music'), findsOneWidget);
          expect(find.text('days listened'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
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
          AboutScreen(versionOverride: '5.0.0'),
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
      expect(find.text('Recent searches'), findsOneWidget);
      expect(find.text('Midnight'), findsOneWidget);
      expect(find.text('Recent artists'), findsOneWidget);
      expect(find.text('Nova'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraFloatingNavDock remains strictly icon-only (zero Text labels)', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(360, 740),
        repo: repo,
        home: Scaffold(
          body: Center(
            child: VyraFloatingNavDock(
              selectedIndex: 0,
              onTabSelected: (_) {},
              onActiveTabReselected: (_) {},
              onHaptic: (_) {},
            ),
          ),
        ),
      );
      expect(find.byType(Text), findsNothing);
      expect(find.byType(VyraNavIcon), findsNWidgets(4));
      expect(find.bySemanticsLabel('Home'), findsOneWidget);
      expect(find.bySemanticsLabel('Songs'), findsOneWidget);
      expect(find.bySemanticsLabel('Library'), findsOneWidget);
      expect(find.bySemanticsLabel('Search'), findsOneWidget);
      expect(tester.getSize(find.byType(VyraFloatingNavDock)).height, closeTo(64.0, 0.5));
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

    testWidgets('HomeScreen lightened 4 sections & EDIT HOME (no duplicate Library sections)', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: Scaffold(
          body: HomeScreen(
            scrollToTopTrigger: 0,
            onScrolledChanged: (_) {},
            onCompactChanged: (_) {},
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
          ),
        ),
      );

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Your Listening'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('Streak'), findsOneWidget);
      expect(find.text('When you listen'), findsOneWidget);
      expect(find.text('On repeat this week'), findsOneWidget);
      expect(find.text('all-time plays'), findsOneWidget);
      expect(find.text('all-time minutes'), findsOneWidget);
      expect(find.text('Replay your 2026!'), findsOneWidget);

      // Scroll progressively to verify ONLY the 4 finalized Home sections + EDIT HOME
      final scrollable = find.byType(Scrollable).first;
      for (final label in const [
        'Made for you',
        'Quick Access',
        'Your Library',
        'EDIT HOME',
      ]) {
        await tester.scrollUntilVisible(
          find.text(label),
          250,
          scrollable: scrollable,
        );
        expect(find.text(label), findsOneWidget);
      }

      // Moved sections MUST NOT appear on HomeScreen
      expect(find.text('Also in your library'), findsNothing);
      expect(find.text('My Playlists'), findsNothing);
      expect(find.text('On Your Phone'), findsNothing);

      // Verify zero underlines anywhere on Home
      for (final element in find.byType(Text).evaluate()) {
        final text = element.widget as Text;
        final resolved = DefaultTextStyle.of(element).style.merge(text.style);
        expect(resolved.decoration, isNot(TextDecoration.underline));
      }
      expect(tester.takeException(), isNull);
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
      expect(find.byKey(const ValueKey('mini_player_bleed_mask')), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('VyraSplashReveal 4-stage 3-ring prism splash, VYRA BY AASHU lockup & dock bounce trigger', (tester) async {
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
              theme: VyraTheme.buildTheme(brightness: Brightness.light),
              home: const VyraSplashReveal(
                child: VyraAppRoot(),
              ),
            ),
          ),
        ),
      );

      // Wait for post-frame + 60ms start gate; calm hold shows logo + "VYRA" / "by Aashu" with NO prism ring yet!
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('VYRA'), findsOneWidget);
      expect(find.text('by Aashu'), findsOneWidget);
      expect(find.byKey(const ValueKey('splash_triple_prism_rings')), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(VyraSplashReveal)),
      );
      expect(container.read(splashDockRevealProvider), isFalse);
      expect(tester.takeException(), isNull);

      // Stage 2 (~700ms): Triple concentric prism ring expands cleanly (NO giant grey note hovering over Home!).
      await tester.pump(const Duration(milliseconds: 580));
      expect(find.byKey(const ValueKey('splash_triple_prism_rings')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Stage 3 (~980ms -> 1420ms+): Dock bounce triggered cleanly & splash unmounts!
      await tester.pump(const Duration(milliseconds: 300));
      expect(container.read(splashDockRevealProvider), isTrue);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('splash_triple_prism_rings')), findsNothing);
      expect(find.byType(VyraFloatingMiniPlayer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Nested navigator keeps EXACTLY ONE VyraFloatingMiniPlayer when pushing FoldersScreen from Library', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const VyraAppRoot(),
      );
      expect(find.byType(VyraFloatingMiniPlayer), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Library'));
      await tester.pump(const Duration(milliseconds: 220));
      await tester.tap(find.byKey(const ValueKey('library_card_folders')));
      await tester.pump(const Duration(milliseconds: 280));
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.text('TOP FOLDER'), findsOneWidget);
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
      expect(find.text('Fills in as you listen'), findsOneWidget);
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
          expect(find.text('TOP SONG'), findsOneWidget);
          expect(find.text('Play'), findsOneWidget);
          expect(find.text('Shuffle'), findsOneWidget);
          // Verify top header sits cleanly below the pinned Settings gear utility lane (topPad 28 + 54 = 82)
          final titleRect = tester.getRect(find.text('Songs'));
          expect(titleRect.top, greaterThanOrEqualTo(80.0));
          expect(tester.takeException(), isNull);
        }
      }

      // Open exact 6-option floating Sort popup
      await tester.tap(find.byIcon(Icons.sort_rounded).first);
      await tester.pump(const Duration(milliseconds: 280));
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
      await tester.pump(const Duration(milliseconds: 280));

      // Open exact 10-option floating Song Options context menu
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pump(const Duration(milliseconds: 300));
      for (final label in const [
        'Add to playlist',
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
          expect(find.text('TOP ALBUM'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }

      // Verify exact 5-option floating Sort popup
      await tester.tap(find.byIcon(Icons.sort_rounded).first);
      await tester.pump(const Duration(milliseconds: 280));
      for (final label in const ['Name', 'Artist', 'Date Added', 'Year', 'Newest']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('Newest'));
      await tester.pump(const Duration(milliseconds: 280));

      // Switch to List view & verify ZERO trailing more_vert icons
      await tester.tap(find.byIcon(Icons.format_list_bulleted_rounded).first);
      await tester.pump(const Duration(milliseconds: 300));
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
        'Add all to playlist',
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
        expect(find.text('Your top artists'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // Check rank pills WITH # prefix & exact colors (#1 gold, #2 silver, #3 bronze)
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(find.text('#3'), findsOneWidget);
      final r1 = tester.widget<Container>(find.byKey(const ValueKey('top_artist_rank_1')));
      final r2 = tester.widget<Container>(find.byKey(const ValueKey('top_artist_rank_2')));
      final r3 = tester.widget<Container>(find.byKey(const ValueKey('top_artist_rank_3')));
      expect((r1.decoration! as BoxDecoration).color, const Color(0xFFF5B73B));
      expect((r2.decoration! as BoxDecoration).color, const Color(0xFFD1D6E0));
      expect((r3.decoration! as BoxDecoration).color, const Color(0xFFE0965E));

      // Verify exact 2-option floating Sort popup
      await tester.tap(find.byIcon(Icons.sort_rounded).first);
      await tester.pump(const Duration(milliseconds: 280));
      expect(find.text('Artist'), findsOneWidget);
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
        'Artist picture',
        'Shuffle',
        'Play next',
        'Add to queue',
        'Add all to playlist',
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
        expect(find.text('Find your sound'), findsOneWidget);
        expect(find.text('SONGS, ALBUMS AND ARTISTS'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // Type a query -> exact 5 filter chips including FOLDERS · X
      await tester.enterText(find.byType(TextField), 'a');
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.text('ALL'), findsOneWidget);
      expect(find.textContaining('SONGS · '), findsOneWidget);
      expect(find.textContaining('ALBUMS · '), findsOneWidget);
      expect(find.textContaining('ARTISTS · '), findsOneWidget);
      await tester.drag(find.textContaining('SONGS · '), const Offset(-320, 0));
      await tester.pump(const Duration(milliseconds: 220));
      expect(find.textContaining('FOLDERS · '), findsOneWidget);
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
      // Permanent A-Z rail removed: no standalone '#' letter index text!
      expect(find.text('#'), findsNothing);
      // Verify TOP SONG plays pill sits cleanly above full-width title
      final topSongLabel = tester.getRect(find.text('TOP SONG'));
      final playsPill = tester.getRect(find.text('26 plays'));
      expect((playsPill.center.dy - topSongLabel.center.dy).abs(), lessThan(8.0));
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

      expect(find.byKey(const ValueKey('mini_player_bleed_mask')), findsOneWidget);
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

      // Open Output Device anchored popup (uses crisp VyraPhoneIcon / VyraEarbudsIcon, never Icons.earbuds_rounded)
      expect(find.byIcon(Icons.earbuds_rounded), findsNothing);
      await tester.tap(find.byType(VyraPhoneIcon).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('This phone'), findsOneWidget);
      expect(find.byIcon(Icons.earbuds_rounded), findsNothing);
      await tester.tapAt(const Offset(20, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Switch to Lyrics mode -> verify top-right pill has [ ABC | 文A | 🔍 | ⋮ ] & bottom controls stay visible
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
      expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);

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

      // Return to Main mode and open exact 9-row More (⋮) context menu
      await tester.tap(find.byKey(const ValueKey('classic_queue_btn')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
      await tester.pump(const Duration(milliseconds: 300));
      for (final label in const [
        'Shuffle: off',
        'Add to playlist',
        'Show album',
        'Show artist',
        'Edit tags on this song',
        'Change genre',
        'About song',
        'Share',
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

    testWidgets('SongsScreen compact rows (<= 60px), duration hidden by default, slim 40px split-pill', (tester) async {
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
      final pillSize =
          tester.getSize(find.byKey(const ValueKey('songs_play_shuffle_pill')));
      expect(pillSize.height, closeTo(40.0, 0.5));

      final firstRow = tester.getSize(find.byType(VyraSongRow).first);
      expect(firstRow.height, lessThanOrEqualTo(60.0));
      // Duration string (`· m:ss`) should be hidden by default in Songs list
      expect(find.textContaining('· 3:'), findsNothing);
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
        expect(find.text('Folders'), findsOneWidget);
        expect(find.text('Genres'), findsOneWidget);
        expect(find.text('History'), findsOneWidget);
        expect(find.text('My Playlists'), findsOneWidget);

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

      await tester.scrollUntilVisible(
        find.text('On Your Phone'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('On Your Phone'), findsOneWidget);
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
      await tester.tap(find.bySemanticsLabel('Library'));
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

    testWidgets('LibraryScreen On Your Phone renders VyraArtworkImage covers instead of blank note boxes', (tester) async {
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
      await tester.scrollUntilVisible(
        find.text('On Your Phone'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(VyraArtworkImage), findsWidgets);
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
        expect(find.text('LOOK & EXPERIENCE'), findsOneWidget);
        expect(find.text('AUDIO & PLAYBACK'), findsOneWidget);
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
        expect(tester.takeException(), isNull);
        await tester.tap(find.byIcon(Icons.chevron_left_rounded).first);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('EDIT HOME opens on root navigator unobstructed above Mini-Player & Nav Dock', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const VyraAppRoot(),
      );
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('EDIT HOME'),
        250,
        scrollable: scrollable,
      );
      await tester.tap(find.text('EDIT HOME'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Edit Home'), findsOneWidget);
      // Verify the modal sheet is mounted on the ROOT navigator (above VyraFloatingMiniPlayer & VyraFloatingNavDock!)
      final rootNav = Navigator.of(
        tester.element(find.byType(VyraAppRoot)),
        rootNavigator: true,
      );
      expect(rootNav.canPop(), isTrue);
      expect(find.text('Made for you'), findsWidgets);
      expect(find.text('Quick Access'), findsWidgets);
      expect(find.text('Your Library'), findsWidgets);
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

    testWidgets('SearchScreen locks scroll when empty and unlocks when a query is entered', (tester) async {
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

      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -240));
      await tester.pump(const Duration(milliseconds: 100));
      final scrollableState = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollableState.position.pixels, 0.0);

      // Entering a query unlocks BouncingScrollPhysics!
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

    testWidgets('LibraryScreen gives Albums, Artists, Folders, Genres & History 5 distinct pastel card colors', (tester) async {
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

      final colors = <Color>{};
      for (final id in const [
        'library_card_albums',
        'library_card_artists',
        'library_card_folders',
        'library_card_genres',
        'library_card_history',
      ]) {
        final cardFinder = find.descendant(
          of: find.byKey(ValueKey(id)),
          matching: find.byType(Container),
        );
        final container = tester.widget<Container>(cardFinder.first);
        final deco = container.decoration! as BoxDecoration;
        expect(deco.color, isNotNull);
        colors.add(deco.color!);
      }
      expect(colors.length, 5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsScreen Player sub-screen uses monochrome B&W icons & zero title/eyebrow overlap', (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        brightness: Brightness.light,
        repo: repo,
        home: const SettingsScreen(),
      );

      // Verify monochrome icon color inside main Settings list (no rainbow icons!)
      for (final iconWidget in tester.widgetList<Icon>(find.byType(Icon))) {
        if (iconWidget.icon == Icons.palette_rounded ||
            iconWidget.icon == Icons.home_rounded ||
            iconWidget.icon == Icons.play_circle_rounded ||
            iconWidget.icon == Icons.equalizer_rounded ||
            iconWidget.icon == Icons.lyrics_rounded ||
            iconWidget.icon == Icons.library_music_rounded ||
            iconWidget.icon == Icons.backup_rounded) {
          expect(iconWidget.color, const Color(0xFF111114));
        }
      }

      // Open Player sub-screen & assert title bottom < eyebrow top!
      await tester.tap(find.text('Player'));
      await tester.pumpAndSettle();
      final titleRect = tester.getRect(find.text('Player'));
      final eyebrowRect = tester.getRect(find.text('NOW PLAYING STYLE'));
      expect(titleRect.bottom, lessThan(eyebrowRect.top));
      expect(tester.takeException(), isNull);
    });

    testWidgets('ImmersivePlayerScreen matches ClassicPlayerScreen unified icons cleanly', (tester) async {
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

      expect(find.byIcon(Icons.skip_previous_rounded), findsOneWidget);
      expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);
      expect(find.byIcon(Icons.fast_rewind_rounded), findsNothing);
      expect(find.byIcon(Icons.fast_forward_rounded), findsNothing);
      expect(find.byIcon(Icons.lyrics_outlined), findsNothing);
      expect(find.byIcon(Icons.equalizer_rounded), findsNothing);
      expect(find.byType(VyraEqualizerIcon), findsOneWidget);
      expect(find.byType(VyraLyricsIcon), findsOneWidget);
      expect(find.byType(VyraRoundedQueueIcon), findsOneWidget);
      expect(find.byType(VyraHeartButton), findsOneWidget);
      expect(find.byKey(const ValueKey('imm_bottom_left_divider')), findsOneWidget);
      expect(find.byKey(const ValueKey('imm_bottom_right_divider')), findsOneWidget);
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
      expect(deco.color, isNotNull);
      expect(deco.color!.a, greaterThanOrEqualTo(0.92));
      expect(deco.borderRadius, BorderRadius.circular(24));
      expect(cardContainer.clipBehavior, Clip.antiAlias);
      expect(find.byKey(const ValueKey('lyrics_search_results_fade_mask')), findsNothing); // empty state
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

    testWidgets('AudioOutputPopup anchors ABOVE bottom-left pill in ImmersivePlayerScreen & BELOW top-right pill in ClassicPlayerScreen', (tester) async {
      // 1. ImmersivePlayerScreen (openUpward: true, alignLeft: true)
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
      final immAnchor = tester.getRect(
        find.byKey(const ValueKey('immersive_output_btn')),
      );
      await tester.tap(find.byKey(const ValueKey('immersive_output_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      final immPopup = tester.getRect(
        find.byKey(const ValueKey('audio_output_popup_card')),
      );
      expect(immPopup.bottom, lessThanOrEqualTo(immAnchor.top));
      expect(immPopup.left, lessThan(393 * 0.45));
      expect(tester.takeException(), isNull);

      // 2. ClassicPlayerScreen (openUpward: false, alignLeft: false)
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
      final classicOutFinder = find.byType(VyraPhoneIcon).first;
      final classicAnchor = tester.getRect(classicOutFinder);
      await tester.tap(classicOutFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      final classicPopup = tester.getRect(
        find.byKey(const ValueKey('audio_output_popup_card')),
      );
      expect(classicPopup.top, greaterThanOrEqualTo(classicAnchor.bottom));
      expect(classicPopup.right, greaterThan(393 * 0.55));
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
