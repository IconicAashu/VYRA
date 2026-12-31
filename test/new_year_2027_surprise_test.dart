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

Future<void> _pumpRealRootWithSplash(
  WidgetTester tester, {
  required VyraSettingsRepository repo,
}) async {
  await tester.binding.setSurfaceSize(const Size(393, 852));
  addTearDown(() => tester.binding.setSurfaceSize(null));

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
        home: const VyraSplashReveal(child: VyraAppRoot()),
      ),
    ),
  );
}

void main() {
  late VyraSettingsRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'vyra_onboarding_done_v5': true,
    });
    final prefs = await SharedPreferences.getInstance();
    repo = VyraSettingsRepository(prefs);
    NewYear2027Surprise.resetForTesting();
  });

  tearDown(() {
    NewYear2027Surprise.resetForTesting();
  });

  group('NewYear2027Surprise mandatory single-route flow', () {
    test('inclusive date gate matches 30 Dec 2026 .. 15 Jan 2027 exactly', () {
      expect(
        NewYear2027Surprise.isWithinSurpriseWindow(
          DateTime(2026, 12, 29, 23, 59, 59),
        ),
        isFalse,
      );
      expect(
        NewYear2027Surprise.isWithinSurpriseWindow(
          DateTime(2026, 12, 30, 0, 0, 0),
        ),
        isTrue,
      );
      expect(
        NewYear2027Surprise.isWithinSurpriseWindow(
          DateTime(2027, 1, 1, 12, 0, 0),
        ),
        isTrue,
      );
      expect(
        NewYear2027Surprise.isWithinSurpriseWindow(
          DateTime(2027, 1, 15, 23, 59, 59),
        ),
        isTrue,
      );
      expect(
        NewYear2027Surprise.isWithinSurpriseWindow(
          DateTime(2027, 1, 16, 0, 0, 0),
        ),
        isFalse,
      );
    });

    testWidgets('Real Dec 30 auto-trigger is mandatory, launches non-skippable fireworks inside same route, auto-closes & marks seen', (tester) async {
      NewYear2027Surprise.clock = () => DateTime(2026, 12, 30, 9, 0);
      await _pumpRealRootWithSplash(tester, repo: repo);

      // Finish splash remount + 600ms calm settle delay
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 1900));
      await tester.pump(const Duration(milliseconds: 680));
      await tester.pump(const Duration(milliseconds: 300));

      // Phase 1: ONLY Celebrate button (no Close, no skip hint!)
      expect(find.text('Happy New Year 2027'), findsOneWidget);
      expect(find.text('— Aashu · VYRA'), findsOneWidget);
      expect(find.text('Celebrate'), findsOneWidget);
      expect(find.text('Close'), findsNothing);
      expect(find.text('Tap anywhere to skip'), findsNothing);

      // Outside barrier tap must NOT dismiss popup
      await tester.tapAt(const Offset(10, 10));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Happy New Year 2027'), findsOneWidget);

      // Back navigation must be blocked by PopScope(canPop: false) (maybePop returns true = handled/blocked).
      final nav = Navigator.of(
        tester.element(find.byType(VyraAppRoot)),
        rootNavigator: true,
      );
      final handled = await nav.maybePop();
      await tester.pump(const Duration(milliseconds: 100));
      expect(handled, isTrue);
      expect(find.text('Happy New Year 2027'), findsOneWidget);
      expect(find.byKey(const ValueKey('ny2027_dialog_card')), findsOneWidget);

      // Not marked seen before Celebrate
      final prefsBefore = await SharedPreferences.getInstance();
      expect(
        prefsBefore.getBool(NewYear2027Surprise.seenPrefsKey) ?? false,
        isFalse,
      );

      // Tap Celebrate -> Fireworks start IMMEDIATELY in the same route!
      await tester.tap(find.byKey(const ValueKey('ny2027_celebrate_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const ValueKey('ny2027_fireworks_overlay')),
        findsOneWidget,
      );
      expect(find.text('Tap anywhere to skip'), findsNothing);
      expect(tester.takeException(), isNull);

      // Sample 600ms & 2200ms frames
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.byKey(const ValueKey('ny2027_fireworks_overlay')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 1600)); // 2200ms
      final fwFinder = find.byKey(const ValueKey('ny2027_fireworks_overlay'));
      expect(
        find.descendant(of: fwFinder, matching: find.text('HAPPY NEW YEAR')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fwFinder, matching: find.text('2027')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fwFinder, matching: find.text('FROM AASHU · VYRA')),
        findsOneWidget,
      );

      // Mid-fireworks tap & Back MUST NOT skip or dismiss!
      await tester.tapAt(const Offset(196, 400));
      await tester.pump(const Duration(milliseconds: 200));
      expect(fwFinder, findsOneWidget);
      final handledMid = await nav.maybePop();
      await tester.pump(const Duration(milliseconds: 200));
      expect(handledMid, isTrue);
      expect(fwFinder, findsOneWidget);

      // Sample 4200ms, then complete past 4800ms -> auto-closes cleanly!
      await tester.pump(const Duration(milliseconds: 1600)); // 4200ms
      expect(
        find.byKey(const ValueKey('ny2027_fireworks_overlay')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 800)); // 5000ms
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey('ny2027_fireworks_overlay')),
        findsNothing,
      );

      // Seen flag persisted cleanly
      final prefsAfter = await SharedPreferences.getInstance();
      expect(prefsAfter.getBool(NewYear2027Surprise.seenPrefsKey), isTrue);

      // Warm resume must NOT re-show once seen
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Happy New Year 2027'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Auto-trigger does NOT show on 29 Dec 2026 or 16 Jan 2027', (tester) async {
      NewYear2027Surprise.clock = () => DateTime(2026, 12, 29, 23, 59);
      await _pumpRealRootWithSplash(tester, repo: repo);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 1900));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Happy New Year 2027'), findsNothing);

      NewYear2027Surprise.clock = () => DateTime(2027, 1, 16, 0, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Happy New Year 2027'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('forcePreview from pushed screen launches Celebrate fireworks & leaves seen flag false', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: VyraTheme.buildTheme(brightness: Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => NewYear2027Surprise.showPopup(
                    ctx,
                    forcePreview: true,
                  ),
                  child: const Text('Preview'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Preview'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.text('Happy New Year 2027'), findsOneWidget);
      expect(find.text('Close'), findsNothing);
      expect(find.text('Celebrate'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ny2027_celebrate_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const ValueKey('ny2027_fireworks_overlay')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 2100));
      final fwFinder = find.byKey(const ValueKey('ny2027_fireworks_overlay'));
      expect(
        find.descendant(of: fwFinder, matching: find.text('HAPPY NEW YEAR')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fwFinder, matching: find.text('2027')),
        findsOneWidget,
      );

      // Wait until auto-close completes
      await tester.pump(const Duration(milliseconds: 3000));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey('ny2027_fireworks_overlay')),
        findsNothing,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(NewYear2027Surprise.seenPrefsKey) ?? false, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NewYear2027DialogCard renders cleanly with zero overflows across viewports & themes', (tester) async {
      for (final spec in const [
        (Size(360, 740), 1.0, Brightness.light),
        (Size(360, 740), 1.15, Brightness.dark),
        (Size(393, 852), 1.0, Brightness.light),
        (Size(412, 915), 1.0, Brightness.dark),
      ]) {
        await tester.binding.setSurfaceSize(spec.$1);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var celebrateTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: VyraTheme.buildTheme(brightness: spec.$3),
            home: MediaQuery(
              data: MediaQueryData(
                size: spec.$1,
                textScaler: TextScaler.linear(spec.$2),
              ),
              child: Scaffold(
                body: NewYear2027DialogCard(
                  onCelebrate: () => celebrateTapped = true,
                ),
              ),
            ),
          ),
        );

        expect(find.text('2027'), findsOneWidget);
        expect(find.text('Happy New Year 2027'), findsOneWidget);
        expect(find.text('— Aashu · VYRA'), findsOneWidget);
        expect(find.text('Close'), findsNothing);
        expect(find.text('Celebrate'), findsOneWidget);

        for (final element in find.byType(Text).evaluate()) {
          final text = element.widget as Text;
          final resolved = DefaultTextStyle.of(element).style.merge(text.style);
          expect(resolved.decoration, isNot(TextDecoration.underline));
        }

        await tester.tap(find.text('Celebrate'));
        expect(celebrateTapped, isTrue);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
