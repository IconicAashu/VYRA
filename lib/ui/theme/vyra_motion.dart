import 'package:material_ui/material_ui.dart';

/// 1:1 port of Kotlin `VyraMotion.kt` spring physics & transition tokens.
class VyraMotion {
  const VyraMotion._();

  static const int tabSlideEnterDurationMs = 240;
  static const int tabSlideExitDurationMs = 210;
  static const int tabFadeDurationMs = 200;
  static const int tabCrossfadeDurationMs = 170;
  static const Duration tabCrossfade =
      Duration(milliseconds: tabCrossfadeDurationMs);
  static const Curve tabEasing = Cubic(0.22, 0.0, 0.0, 1.0);

  static const int dockVisibilityEnterMs = 220;
  static const int dockVisibilityExitMs = 180;
  static const int dockVioraDurationMs = 240;
  static const Curve dockVioraEasing = Cubic(0.2, 0.0, 0.0, 1.0);
  static const double dockPillDamping = 0.78;
  static const double dockPillStiffness = 380.0;
  static const double dockIconScaleActive = 1.08;
  static const double dockIconScaleDamping = 0.58;
  static const double dockIconScaleStiffness = 440.0;
  static const int dockIconColorDurationMs = 160;

  static const double playerSheetDamping = 0.86;
  static const double playerSheetStiffness = 360.0;
  static const double playerMorphDamping = 0.94;
  static const double playerMorphStiffness = 320.0;
  static const double playerArtworkBreathDamping = 0.72;
  static const double playerArtworkBreathStiffness = 280.0;
  static const int playerArtworkCrossfadeMs = 300;
  static const int backdropCrossfadeMs = 380;
  static const double playerHeartBounceDamping = 0.58;
  static const double playerHeartBounceStiffness = 420.0;
  static const double playerControlPressedScale = 0.91;
  static const int playerControlPressDurationMs = 120;
  static const double pressScaleCard = 0.95;

  /// Converts Compose `(dampingRatio, stiffness)` into Flutter `SpringDescription`.
  static SpringDescription springSpec({
    required double dampingRatio,
    required double stiffness,
    double mass = 1.0,
  }) {
    return SpringDescription.withDampingRatio(
      mass: mass,
      stiffness: stiffness,
      ratio: dampingRatio,
    );
  }

  static final SpringDescription playerSheetSpring = springSpec(
    dampingRatio: playerSheetDamping,
    stiffness: playerSheetStiffness,
  );

  static final SpringDescription playerMorphSpring = springSpec(
    dampingRatio: playerMorphDamping,
    stiffness: playerMorphStiffness,
  );

  static final SpringDescription dockPillSpring = springSpec(
    dampingRatio: dockPillDamping,
    stiffness: dockPillStiffness,
  );

  static final SpringDescription dockNudgeSpring = springSpec(
    dampingRatio: 0.52,
    stiffness: 520.0,
  );

  static final SpringDescription fluidSpring = springSpec(
    dampingRatio: 0.78,
    stiffness: 380.0,
  );

  static final SpringDescription gentleSpring = springSpec(
    dampingRatio: 0.80,
    stiffness: 340.0,
  );

  static final SpringDescription snappySpring = springSpec(
    dampingRatio: 0.78,
    stiffness: 380.0,
  );

  static final SpringDescription subtleBounceSpring = springSpec(
    dampingRatio: 0.68,
    stiffness: 400.0,
  );

  static final SpringDescription artworkBreathSpring = springSpec(
    dampingRatio: 0.72,
    stiffness: 300.0,
  );

  static final SpringDescription splashDockSpring = springSpec(
    dampingRatio: 0.80,
    stiffness: 350.0,
  );

  static final SpringDescription compactMorphSpring = springSpec(
    dampingRatio: 0.86,
    stiffness: 380.0,
  );

  static final SpringDescription heartBounceSpring = springSpec(
    dampingRatio: playerHeartBounceDamping,
    stiffness: playerHeartBounceStiffness,
  );
}

/// Crisp, opaque 200ms route transition (zero 50/50 semi-transparent double exposure).
/// Incoming page sits on an opaque canvas and fades in rapidly (`Interval(0.0, 0.55)`)
/// while scaling subtly (`0.965 -> 1.0`).
Route<T> vyraPushRoute<T>(
  Widget page, {
  Duration? duration,
  Color? opaqueBackdrop,
}) {
  return PageRouteBuilder<T>(
    opaque: true,
    transitionDuration: duration ?? const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, _, _) {
      final bg = opaqueBackdrop ?? Theme.of(context).scaffoldBackgroundColor;
      return ColoredBox(color: bg, child: page);
    },
    transitionsBuilder: (context, anim, _, child) {
      final fade = CurvedAnimation(
        parent: anim,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
        reverseCurve: const Interval(0.45, 1.0, curve: Curves.easeInCubic),
      );
      final scale = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: fade,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.965, end: 1.0).animate(scale),
          child: child,
        ),
      );
    },
  );
}
