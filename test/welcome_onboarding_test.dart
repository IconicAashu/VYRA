import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyra/audio/vyra_audio_handler.dart';
import 'package:vyra/core/models/library_aggregator.dart';
import 'package:vyra/core/models/models.dart';
import 'package:vyra/core/platform/ios_stub_vyra_platform_bridge.dart';
import 'package:vyra/data/album_bio_service.dart';
import 'package:vyra/data/settings/vyra_settings_repository.dart';
import 'package:vyra/features/lyrics/lyrics_repository.dart';
import 'package:vyra/features/onboarding/vyra_welcome_screen.dart';
import 'package:vyra/features/root/vyra_app_root.dart';
import 'package:vyra/features/seasonal/new_year_2027_surprise.dart';
import 'package:vyra/features/splash/vyra_splash_reveal.dart';
import 'package:vyra/providers/vyra_providers.dart';
import 'package:vyra/providers/vyra_ui_providers.dart';
import 'package:vyra/ui/theme/vyra_theme.dart';

class _NoopAudioHandler implements VyraAudioHandler {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _EmptyLibraryNotifier extends LibraryNotifier {
  @override
  LibraryState build() => const LibraryState(songs: [], hasPermission: true);
}

class _EmptyFavoritesNotifier extends FavoritesNotifier {
  @override
  Set<String> build() => const {};
}

class _EmptyRecentsNotifier extends RecentPlaysNotifier {
  @override
  List<String> build() => const [];
}

class _EmptyPlaylistsNotifier extends PlaylistsNotifier {
  @override
  List<Playlist> build() => const [];
}

class _EmptyLyricsNotifier extends ActiveLyricsNotifier {
  @override
  Map<String, LyricsData?> build() => const {};

  @override
  Future<LyricsData?> ensureLoaded(Song song) async => null;
}

class _EmptyArtistsNotifier extends ArtistCustomizationsNotifier {
  @override
  Map<String, ArtistCustomization> build() => const {};
}

void _assertNoUnderlines(WidgetTester tester) {
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    expect(
      widget.style?.decoration,
      isNot(equals(TextDecoration.underline)),
      reason: 'Unexpected underline on "${widget.data}"',
    );
  }
}

void main() {
  late VyraSettingsRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    repo = VyraSettingsRepository(prefs);
    NewYear2027Surprise.resetForTesting();
  });

  tearDown(() {
    NewYear2027Surprise.resetForTesting();
  });

  testWidgets('All 3 VyraWelcomeScreen pages render cleanly across viewports & themes with zero overflow/underlines', (tester) async {
    for (final spec in const [
      (Size(360, 740), 1.0, Brightness.light),
      (Size(360, 740), 1.15, Brightness.dark),
      (Size(393, 852), 1.0, Brightness.light),
      (Size(412, 915), 1.0, Brightness.dark),
    ]) {
      await tester.binding.setSurfaceSize(spec.$1);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vyraSettingsRepoProvider.overrideWithValue(repo),
            vyraPlatformBridgeProvider
                .overrideWithValue(const StubVyraPlatformBridge()),
            vyraAudioHandlerProvider.overrideWithValue(_NoopAudioHandler()),
            libraryProvider.overrideWith(_EmptyLibraryNotifier.new),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: spec.$3),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: TextScaler.linear(spec.$2),
              ),
              child: child!,
            ),
            home: VyraWelcomeScreen(
              key: ValueKey('welcome_${spec.$1}_${spec.$2}_${spec.$3}'),
              audioPermissionChecker: () async => false,
              notificationPermissionChecker: () async => false,
              onRequestAudioPermission: () async => true,
              onRequestNotificationPermission: () async => true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Page 1
      expect(find.text('Welcome to VYRA'), findsOneWidget);
      expect(find.text('Lossless Audio'), findsOneWidget);
      _assertNoUnderlines(tester);
      expect(tester.takeException(), isNull);

      // Page 2
      await tester.tap(find.byKey(const ValueKey('welcome_continue_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Tailored to how you listen'), findsOneWidget);
      expect(find.text('Classic'), findsOneWidget);
      expect(find.text('Immersive'), findsOneWidget);
      _assertNoUnderlines(tester);
      expect(tester.takeException(), isNull);

      // Page 3
      await tester.tap(find.byKey(const ValueKey('welcome_continue_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Ready to play your library'), findsOneWidget);
      expect(find.text('Restore from a backup file'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
      _assertNoUnderlines(tester);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Style selection persists, Skip jumps to Page 2, Get Started routes to Home & delays NewYear2027Surprise until after setup', (tester) async {
    await tester.binding.setSurfaceSize(const Size(393, 852));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    NewYear2027Surprise.clock = () => DateTime(2026, 12, 30, 9, 0);
    final emptyDashboard = LibraryAggregator.buildDashboard(
      dailyStats: const [],
      songDailyStats: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vyraSettingsRepoProvider.overrideWithValue(repo),
          vyraPlatformBridgeProvider
              .overrideWithValue(const StubVyraPlatformBridge()),
          vyraAudioHandlerProvider.overrideWithValue(_NoopAudioHandler()),
          libraryProvider.overrideWith(_EmptyLibraryNotifier.new),
          favoriteIdsProvider.overrideWith(_EmptyFavoritesNotifier.new),
          recentSongIdsProvider.overrideWith(_EmptyRecentsNotifier.new),
          playlistsProvider.overrideWith(_EmptyPlaylistsNotifier.new),
          activeLyricsProvider.overrideWith(_EmptyLyricsNotifier.new),
          artistCustomizationsProvider.overrideWith(_EmptyArtistsNotifier.new),
          albumBioProvider.overrideWith((ref, album) async => null),
          listeningDashboardProvider.overrideWith((_) async => emptyDashboard),
          hourlyPlaysProvider
              .overrideWith((_) async => List<int>.filled(24, 0)),
          listeningHistoryProvider.overrideWith((_) async => const []),
          playbackSnapshotProvider.overrideWith(
            (_) => Stream.value(const VyraPlaybackSnapshot()),
          ),
          playbackPositionProvider
              .overrideWith((_) => Stream.value(Duration.zero)),
        ],
        child: MaterialApp(
          theme: VyraTheme.buildTheme(brightness: Brightness.dark),
          home: const VyraSplashReveal(
            child: _TestEntryWithHooks(),
          ),
        ),
      ),
    );

    // Finish splash -> lands on VyraWelcomeScreen (NOT HomeScreen!)
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Welcome to VYRA'), findsOneWidget);
    // New Year 2027 popup must NOT stack on top of Welcome!
    expect(find.text('Happy New Year 2027'), findsNothing);

    // Select Immersive on Page 2 -> verify persisted!
    await tester.tap(find.byKey(const ValueKey('welcome_continue_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('welcome_style_immersive')));
    await tester.pumpAndSettle();
    expect(repo.loadSettings().playerUiStyle, VyraPlayerUiStyle.immersive);

    // Back to Page 1 -> Skip jumps straight to Page 2 (does NOT bypass setup)
    await tester.tap(find.byKey(const ValueKey('welcome_back_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('welcome_skip_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Ready to play your library'), findsOneWidget);
    expect(repo.isOnboardingDone(), isFalse);

    // Tap Get Started -> sets vyra_onboarding_done_v5 = true & enters HomeScreen!
    await tester.tap(find.byKey(const ValueKey('welcome_get_started_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(repo.isOnboardingDone(), isTrue);
    expect(find.byType(VyraAppRoot), findsOneWidget);

    // Now after the calm settle delay (~600ms), NewYear2027Surprise appears cleanly!
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Happy New Year 2027'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _TestEntryWithHooks extends ConsumerWidget {
  const _TestEntryWithHooks();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(onboardingDoneProvider);
    return done
        ? const VyraAppRoot()
        : VyraWelcomeScreen(
            audioPermissionChecker: () async => true,
            notificationPermissionChecker: () async => true,
            onRequestAudioPermission: () async => true,
            onRequestNotificationPermission: () async => true,
            onFinished: () =>
                ref.read(splashDockRevealProvider.notifier).setRevealed(true),
          );
  }
}
