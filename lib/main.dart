import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio/vyra_audio_handler.dart';
import 'core/models/models.dart';
import 'core/platform/vyra_platform_bridge_factory.dart';
import 'data/db/vyra_database.dart';
import 'data/settings/vyra_settings_repository.dart';
import 'features/onboarding/vyra_welcome_screen.dart';
import 'features/splash/vyra_splash_reveal.dart';
import 'providers/vyra_providers.dart';
import 'ui/theme/vyra_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep decoded album thumbnails hot in RAM/GPU cache during fast scrolling.
  PaintingBinding.instance.imageCache.maximumSize = 500;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 128 << 20;

  final prefs = await SharedPreferences.getInstance();
  final settingsRepo = VyraSettingsRepository(prefs);
  final initialSettings = settingsRepo.loadSettings();
  final database = await VyraDatabase.openDefault();
  final platformBridge = createDefaultVyraPlatformBridge();

  // Global Dart crash logger saving last crash trace to app_files/vyra_last_crash.log.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    final trace =
        '[FlutterError ${DateTime.now().toIso8601String()}]\n${details.exceptionAsString()}\n${details.stack ?? ''}\n';
    unawaited(platformBridge.appendCrashLog(trace));
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    final trace =
        '[PlatformError ${DateTime.now().toIso8601String()}]\n$error\n$stack\n';
    unawaited(platformBridge.appendCrashLog(trace));
    return false;
  };

  // True transparent edge-to-edge or immersive sticky full-screen mode.
  await SystemChrome.setEnabledSystemUIMode(
    initialSettings.fullScreenMode
        ? SystemUiMode.immersiveSticky
        : SystemUiMode.edgeToEdge,
  );
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      systemStatusBarContrastEnforced: false,
    ),
  );

  final audioHandler = await initVyraAudioHandler(
    settingsRepo: settingsRepo,
    database: database,
    platformBridge: platformBridge,
  );

  runApp(
    ProviderScope(
      overrides: [
        vyraPlatformBridgeProvider.overrideWithValue(platformBridge),
        vyraDatabaseProvider.overrideWithValue(database),
        vyraSettingsRepoProvider.overrideWithValue(settingsRepo),
        vyraAudioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const VyraApp(),
    ),
  );
}

class _VyraScrollBehavior extends MaterialScrollBehavior {
  const _VyraScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => vyraScrollPhysics;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}

class VyraApp extends ConsumerWidget {
  const VyraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(vyraSettingsProvider);
    final themeMode = switch (settings.themeMode) {
      VyraThemeMode.system => ThemeMode.system,
      VyraThemeMode.light => ThemeMode.light,
      VyraThemeMode.dark => ThemeMode.dark,
    };

    return MaterialApp(
      title: 'VYRA',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _VyraScrollBehavior(),
      themeMode: themeMode,
      theme: VyraTheme.buildTheme(
        brightness: Brightness.light,
        accentPreset: settings.accentPreset,
      ),
      darkTheme: VyraTheme.buildTheme(
        brightness: Brightness.dark,
        accentPreset: settings.accentPreset,
      ),
      builder: (context, child) {
        // ONE permanent immutable transparent edge-to-edge SystemUiOverlayStyle
        // (never re-emitted on player open/close — eliminates One UI bottom bar flash!).
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlayStyle = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
          systemStatusBarContrastEnforced: false,
          statusBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const VyraSplashReveal(child: VyraAppEntry()),
    );
  }
}
