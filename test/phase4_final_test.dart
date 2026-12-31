import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyra/core/platform/ios_stub_vyra_platform_bridge.dart';
import 'package:vyra/data/settings/vyra_settings_repository.dart';
import 'package:vyra/features/equalizer/equalizer_controller.dart';
import 'package:vyra/features/player/vyra_live_audio_meter.dart';
import 'package:vyra/features/settings/about_developer_screen.dart';
import 'package:vyra/features/settings/about_screen.dart';
import 'package:vyra/features/settings/settings_screen.dart';
import 'package:vyra/providers/vyra_providers.dart';
import 'package:vyra/ui/theme/vyra_theme.dart';

class _EmptyLibraryNotifier extends LibraryNotifier {
  @override
  LibraryState build() => const LibraryState(songs: [], hasPermission: true);
}

void main() {
  group('Unified Equalizer math & shared state', () {
    test('semitone pitch multiplier follows 2^(semitones/12)', () {
      expect(VyraEqualizerModel.pitchMultiplierFromSemitones(0), closeTo(1.0, 0.0001));
      expect(VyraEqualizerModel.pitchMultiplierFromSemitones(12), closeTo(2.0, 0.0001));
      expect(VyraEqualizerModel.pitchMultiplierFromSemitones(-12), closeTo(0.5, 0.0001));
    });

    test('switches 9-band presets, exports & imports JSON cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = VyraSettingsRepository(prefs);

      final container = ProviderContainer(
        overrides: [
          vyraSettingsRepoProvider.overrideWithValue(repo),
          vyraPlatformBridgeProvider
              .overrideWithValue(const StubVyraPlatformBridge()),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(equalizerProvider.notifier);
      ctrl.selectPreset('Bass boost');
      final afterPreset = container.read(equalizerProvider);
      expect(afterPreset.selectedPreset, 'Bass boost');
      expect(afterPreset.eqEnabled, isTrue);
      expect(afterPreset.nineBands.first, 0.75);

      final exported = afterPreset.toExportJson();
      ctrl.selectPreset('Balanced');
      expect(container.read(equalizerProvider).nineBands.first, 0.0);

      final imported = ctrl.importPresetJson(exported);
      expect(imported, isTrue);
      expect(container.read(equalizerProvider).nineBands.first, 0.75);
    });
  });

  group('AudioEnergyEnvelope interpolation', () {
    test('interpolates linearly at arbitrary positionMs', () {
      const env = AudioEnergyEnvelope(
        songId: 's1',
        binDurationMs: 100,
        bass: [0.0, 1.0, 0.5],
        mid: [0.2, 0.8, 0.4],
        rms: [0.1, 0.9, 0.3],
      );
      final midSample = env.sampleAt(50);
      expect(midSample.bassEnergy, closeTo(0.5, 0.001));
      expect(midSample.vocalMidEnergy, closeTo(0.5, 0.001));
      expect(midSample.overallRms, closeTo(0.5, 0.001));
      expect(midSample.beatPulse, greaterThan(0.0));
    });
  });

  group('About, About Developer & Settings Root', () {
    testWidgets('AboutScreen iOS Inset Grouped shows app-only items with zero duplication & dark/light parity', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = VyraSettingsRepository(prefs);

      for (final brightness in [Brightness.dark, Brightness.light]) {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              vyraSettingsRepoProvider.overrideWithValue(repo),
              vyraPlatformBridgeProvider
                  .overrideWithValue(const StubVyraPlatformBridge()),
              libraryProvider.overrideWith(_EmptyLibraryNotifier.new),
            ],
            child: MaterialApp(
              theme: VyraTheme.buildTheme(brightness: brightness),
              home: const AboutScreen(versionOverride: '5.1.0'),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(
          scaffold.backgroundColor,
          brightness == Brightness.dark
              ? const Color(0xFF000000)
              : const Color(0xFFF2F2F7),
        );
        expect(
          tester.widget<ListView>(find.byType(ListView).first).physics,
          isA<BouncingScrollPhysics>(),
        );
        expect(find.byKey(const ValueKey('about_ios_app_icon')), findsOneWidget);
        expect(find.text('VYRA'), findsOneWidget);
        expect(find.text('Version 5.1.0 (19)'), findsOneWidget);
        expect(find.text('Software Update'), findsOneWidget);
        expect(find.text('Project Repository'), findsOneWidget);
        expect(find.text('Soundprint 2026'), findsOneWidget);
        expect(find.text('Open Source Licenses'), findsOneWidget);
        final pos =
            tester.state<ScrollableState>(find.byType(Scrollable)).position;
        pos.jumpTo(pos.maxScrollExtent);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Offline · Zero Ads'), findsOneWidget);

        // Strict zero-duplication: NO creator personal links/bio OR developer gateway on AboutScreen!
        expect(find.text('DEVELOPER'), findsNothing);
        expect(find.text('Aashu Kumar'), findsNothing);
        expect(find.text('Email'), findsNothing);
        expect(find.text('aashu@hilmail.co'), findsNothing);
        expect(find.text('Telegram'), findsNothing);
        expect(find.text('Support UPI'), findsNothing);
        expect(find.text('A note from me,'), findsNothing);
        expect(find.text('About Developer'), findsNothing);

        // Zero non-iOS clutter or 3D/VFX personal text
        expect(find.textContaining('//'), findsNothing);
        expect(find.textContaining('3D'), findsNothing);
        expect(find.textContaining('VFX'), findsNothing);
        expect(find.text('LIBRARY'), findsNothing);
        expect(find.text('AUDIO CORE'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('AboutDeveloperScreen iOS Inset Grouped shows creator-only items with zero duplication', (tester) async {
      for (final brightness in [Brightness.dark, Brightness.light]) {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              vyraPlatformBridgeProvider
                  .overrideWithValue(const StubVyraPlatformBridge()),
            ],
            child: MaterialApp(
              theme: VyraTheme.buildTheme(brightness: brightness),
              home: const AboutDeveloperScreen(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(
          scaffold.backgroundColor,
          brightness == Brightness.dark
              ? const Color(0xFF000000)
              : const Color(0xFFF2F2F7),
        );
        expect(
          tester.widget<ListView>(find.byType(ListView).first).physics,
          isA<BouncingScrollPhysics>(),
        );
        expect(find.byKey(const ValueKey('dev_ios_avatar')), findsOneWidget);
        expect(find.text('Aashu Kumar'), findsOneWidget);
        // Handle appears in hero AND GitHub subtitle (distinct roles)
        expect(find.text('@IconicAashu'), findsWidgets);
        expect(find.byKey(const ValueKey('dev_ios_bio_card')), findsOneWidget);
        expect(find.text('GitHub'), findsOneWidget);
        expect(find.text('Email'), findsOneWidget);
        expect(find.text('Telegram'), findsOneWidget);
        expect(find.text('Support UPI'), findsOneWidget);

        // Strict zero-duplication: NO app repo, NO version badge, NO clutter!
        expect(find.text('Project Repository'), findsNothing);
        expect(find.textContaining('Version 5.1.0'), findsNothing);
        expect(find.text('Software Update'), findsNothing);
        expect(find.textContaining('//'), findsNothing);
        expect(find.textContaining('3D'), findsNothing);
        expect(find.textContaining('VFX'), findsNothing);
        expect(find.text('Android'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('SettingsScreen ABOUT card shows About VYRA + About Developer opening AboutDeveloperScreen & strictly 2 App Icons', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = VyraSettingsRepository(prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vyraSettingsRepoProvider.overrideWithValue(repo),
            vyraPlatformBridgeProvider
                .overrideWithValue(const StubVyraPlatformBridge()),
            libraryProvider.overrideWith(_EmptyLibraryNotifier.new),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.dark),
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('About Developer'));
      await tester.pumpAndSettle();
      expect(find.text('About VYRA'), findsOneWidget);
      expect(find.text('About Developer'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('About Developer')).dy,
        greaterThan(tester.getTopLeft(find.text('About VYRA')).dy),
      );

      // Tapping About Developer opens AboutDeveloperScreen directly
      await tester.tap(find.text('About Developer'));
      await tester.pumpAndSettle();
      expect(find.byType(AboutDeveloperScreen), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
      await tester.pumpAndSettle();

      // Navigate into Appearance & Theme and confirm strictly 2 App Icons
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance & Theme'));
      await tester.pumpAndSettle();
      expect(find.text('VYRA Red'), findsOneWidget);
      expect(find.text('VYRA White'), findsOneWidget);
    });
  });
}
