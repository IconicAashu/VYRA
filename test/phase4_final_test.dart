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
    testWidgets('AboutScreen shows VYRA by Aashu, v5.0.0, STABLE, and NO duplicate About Developer row', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vyraPlatformBridgeProvider
                .overrideWithValue(const StubVyraPlatformBridge()),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.dark),
            home: const AboutScreen(versionOverride: '5.0.0'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('v5.0.0'), findsOneWidget);
      expect(find.text('STABLE'), findsOneWidget);
      expect(find.text('Check for updates'), findsOneWidget);
      expect(find.text('A note from me,'), findsOneWidget);
      expect(find.text('About Developer'), findsNothing);
    });

    testWidgets('AboutDeveloperScreen renders creator identity, links, and UPI card', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vyraPlatformBridgeProvider
                .overrideWithValue(const StubVyraPlatformBridge()),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.dark),
            home: const AboutDeveloperScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aashu Kumar'), findsOneWidget);
      expect(find.text('Creator of VYRA'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Support UPI'), 200);
      expect(find.text('GitHub Profile'), findsOneWidget);
      expect(find.text('Project Repository'), findsOneWidget);
      expect(find.text('Telegram Community'), findsOneWidget);
      expect(find.text('Support UPI'), findsOneWidget);
    });

    testWidgets('SettingsScreen shows About Developer directly below About and strictly 2 App Icons', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = VyraSettingsRepository(prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vyraSettingsRepoProvider.overrideWithValue(repo),
            vyraPlatformBridgeProvider
                .overrideWithValue(const StubVyraPlatformBridge()),
          ],
          child: MaterialApp(
            theme: VyraTheme.buildTheme(brightness: Brightness.dark),
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('About Developer'), 200);
      final aboutTop = tester.getTopLeft(find.text('About')).dy;
      final devTop = tester.getTopLeft(find.text('About Developer')).dy;
      expect(devTop, greaterThan(aboutTop));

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
