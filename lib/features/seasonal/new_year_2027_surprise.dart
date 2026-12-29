import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../ui/components/vyra_press_scale.dart';
import '../player/player_sheet_host.dart';

/// Self-contained mandatory one-time **New Year 2027 Surprise Popup & Fireworks
/// Celebration** for VYRA v5.0.0.
///
/// Active automatically ONLY from **30 Dec 2026 (00:00:00)** through
/// **15 Jan 2027 (23:59:59.999)** local device time, shown at most once per
/// user (`vyra_ny2027_seen_v500`). Runs BOTH the wish popup and the ~4.8s
/// fireworks celebration inside **ONE single non-dismissible route** so
/// `Celebrate` ALWAYS launches fireworks instantaneously with zero `Overlay`
/// or `pop()` context race conditions.
class NewYear2027Surprise {
  NewYear2027Surprise._();

  static const String seenPrefsKey = 'vyra_ny2027_seen_v500';

  static final DateTime windowStart = DateTime(2026, 12, 30, 0, 0, 0);
  static final DateTime windowEnd = DateTime(2027, 1, 15, 23, 59, 59, 999);

  static Timer? _pendingTimer;
  static bool _isShowing = false;

  /// Injectable clock for deterministic auto-trigger tests.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Inclusive local-time window check (`30 Dec 2026` .. `15 Jan 2027`).
  static bool isWithinSurpriseWindow([DateTime? now]) {
    final current = now ?? clock();
    return !current.isBefore(windowStart) && !current.isAfter(windowEnd);
  }

  /// Resets internal static flags (for deterministic unit/widget tests).
  @visibleForTesting
  static void resetForTesting() {
    cancelPending();
    _isShowing = false;
    clock = DateTime.now;
  }

  /// Cancels any pending post-splash launch timer (call on root dispose).
  static void cancelPending() {
    _pendingTimer?.cancel();
    _pendingTimer = null;
  }

  /// Safe non-colliding auto-trigger invoked once the splash dock bounce starts
  /// (or right after `VyraSplashReveal` hands off to `VyraAppRoot`).
  static void maybeScheduleAfterSplash(
    BuildContext context, {
    Duration delay = const Duration(milliseconds: 1050),
  }) {
    final now = clock();
    if (!isWithinSurpriseWindow(now)) {
      debugPrint('[NY2027] outside window ($now)');
      return;
    }
    _pendingTimer?.cancel();
    _pendingTimer = Timer(delay, () {
      _pendingTimer = null;
      _attemptAutoShow(context, source: 'post-splash');
    });
  }

  /// Safe warm-resume check so crossing midnight into 30 Dec 2026 or changing
  /// the device date and resuming from Recents still triggers the wish once.
  static void maybeShowOnResume(BuildContext context) {
    final now = clock();
    if (!isWithinSurpriseWindow(now)) {
      debugPrint('[NY2027] resume outside window ($now)');
      return;
    }
    _pendingTimer?.cancel();
    _pendingTimer = Timer(const Duration(milliseconds: 450), () {
      _pendingTimer = null;
      _attemptAutoShow(context, source: 'resume');
    });
  }

  static void _attemptAutoShow(
    BuildContext context, {
    required String source,
  }) {
    if (!context.mounted) {
      debugPrint('[NY2027] ($source) aborted: context unmounted');
      return;
    }
    if (_isShowing) {
      debugPrint('[NY2027] ($source) aborted: already showing');
      return;
    }
    if (vyraPlayerMorphProgress.value > 0.05) {
      debugPrint(
        '[NY2027] ($source) aborted: player open (morph=${vyraPlayerMorphProgress.value.toStringAsFixed(2)})',
      );
      return;
    }
    final rootNav = Navigator.maybeOf(context, rootNavigator: true);
    if (rootNav == null) {
      debugPrint('[NY2027] ($source) aborted: no root navigator');
      return;
    }
    if (rootNav.canPop()) {
      debugPrint('[NY2027] ($source) aborted: modal or pushed route active');
      return;
    }
    unawaited(showPopup(context, forcePreview: false));
  }

  /// Shows the mandatory single-route New Year 2027 wish modal + fireworks.
  /// - When [forcePreview] is `false`: enforces date window & one-time flag,
  ///   persisting `vyra_ny2027_seen_v500 = true` only when the user taps
  ///   `Celebrate` and begins the celebration.
  /// - When [forcePreview] is `true`: bypasses date/flag checks and does NOT
  ///   modify the persisted `seen` flag.
  static Future<void> showPopup(
    BuildContext context, {
    bool forcePreview = false,
  }) async {
    if (_isShowing) {
      debugPrint('[NY2027] showPopup skipped: already showing');
      return;
    }
    if (!forcePreview) {
      final now = clock();
      if (!isWithinSurpriseWindow(now)) {
        debugPrint('[NY2027] outside window ($now)');
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(seenPrefsKey) ?? false) {
        debugPrint('[NY2027] already seen ($seenPrefsKey=true)');
        return;
      }
      if (!context.mounted) {
        debugPrint('[NY2027] aborted after prefs read: context unmounted');
        return;
      }
      if (vyraPlayerMorphProgress.value > 0.05) {
        debugPrint(
          '[NY2027] player open (morph=${vyraPlayerMorphProgress.value.toStringAsFixed(2)})',
        );
        return;
      }
      final checkNav = Navigator.maybeOf(context, rootNavigator: true);
      if (checkNav == null || checkNav.canPop()) {
        debugPrint('[NY2027] root navigator unavailable or modal active');
        return;
      }
    }

    if (!context.mounted) return;
    final rootNav = Navigator.maybeOf(context, rootNavigator: true);
    if (rootNav == null || !rootNav.mounted) {
      debugPrint('[NY2027] showPopup aborted: no root navigator');
      return;
    }

    _isShowing = true;
    debugPrint('[NY2027] popup shown (forcePreview=$forcePreview)');
    try {
      await showGeneralDialog<void>(
        context: rootNav.context,
        useRootNavigator: true,
        barrierDismissible: false,
        barrierLabel: 'New Year 2027',
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, _, _) => _NewYear2027Host(
          forcePreview: forcePreview,
        ),
        transitionBuilder: (_, anim, _, child) {
          final curved =
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(opacity: curved, child: child);
        },
      );
      debugPrint('[NY2027] route closed');
    } finally {
      _isShowing = false;
    }
  }
}

enum _SurprisePhase { popup, celebrating }

/// Single non-dismissible full-screen route host seamlessly switching from
/// mandatory wish modal -> ~4.8s non-skippable fireworks without ever calling
/// `pop()` or `Overlay.maybeOf(...)`!
class _NewYear2027Host extends StatefulWidget {
  const _NewYear2027Host({required this.forcePreview});

  final bool forcePreview;

  @override
  State<_NewYear2027Host> createState() => _NewYear2027HostState();
}

class _NewYear2027HostState extends State<_NewYear2027Host> {
  _SurprisePhase _phase = _SurprisePhase.popup;
  bool _markedSeen = false;
  bool _closed = false;

  Future<void> _markSeenIfNeeded() async {
    if (widget.forcePreview || _markedSeen) return;
    _markedSeen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(NewYear2027Surprise.seenPrefsKey, true);
    debugPrint(
      '[NY2027] marked seen (${NewYear2027Surprise.seenPrefsKey}=true)',
    );
  }

  void _handleCelebrate() {
    if (_phase == _SurprisePhase.celebrating) return;
    debugPrint('[NY2027] celebrate tapped');
    unawaited(HapticFeedback.lightImpact());
    unawaited(_markSeenIfNeeded());
    setState(() => _phase = _SurprisePhase.celebrating);
    debugPrint('[NY2027] fireworks started');
  }

  void _handleFireworksComplete() {
    if (_closed) return;
    _closed = true;
    debugPrint('[NY2027] fireworks completed');
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final celebrating = _phase == _SurprisePhase.celebrating;

    return PopScope(
      canPop: false,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Absorb all outside taps across the entire route!
            Positioned.fill(
              child: GestureDetector(
                key: const ValueKey('ny2027_route_barrier'),
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  color: celebrating
                      ? Colors.transparent
                      : const Color.fromRGBO(0, 0, 0, 0.40),
                ),
              ),
            ),

            // Phase 2: Full-screen non-skippable Fireworks mounted immediately on Celebrate!
            if (celebrating)
              Positioned.fill(
                child: NewYear2027FireworksOverlay(
                  onFinished: _handleFireworksComplete,
                ),
              ),

            // Phase 1: Mandatory Wish Modal fading/scaling out cleanly over 180ms
            IgnorePointer(
              ignoring: celebrating,
              child: AnimatedOpacity(
                opacity: celebrating ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: AnimatedScale(
                  scale: celebrating ? 0.92 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  child: NewYear2027DialogCard(
                    onCelebrate: _handleCelebrate,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Minimalist mandatory wish modal matching `UpdateAvailableDialog` styling
/// (ONLY ONE full-width rounded **`Celebrate`** pill button — no Close/Skip!).
class NewYear2027DialogCard extends StatelessWidget {
  const NewYear2027DialogCard({
    super.key,
    required this.onCelebrate,
  });

  final VoidCallback onCelebrate;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF18181F) : const Color(0xFFFFFFFF);
    final titleFg = isDark ? const Color(0xFFF5F5F7) : const Color(0xFF111114);
    final bodyFg = isDark ? const Color(0xFFB0B0BC) : const Color(0xFF4D4D58);
    final signFg = isDark ? const Color(0xFF8E8E9B) : const Color(0xFF6B6B76);
    final badgeBg = isDark
        ? const Color(0xFFFFD666).withValues(alpha: 0.14)
        : const Color(0xFFF5F0E1);
    final badgeBorder = isDark
        ? const Color(0xFFFFD666).withValues(alpha: 0.34)
        : const Color(0xFFE0CFA0);
    final badgeFg =
        isDark ? const Color(0xFFFFD666) : const Color(0xFF7A5B14);
    final primaryBg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF111114);
    final primaryFg = isDark ? const Color(0xFF0E0E12) : const Color(0xFFFFFFFF);

    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle.merge(
          style: const TextStyle(decoration: TextDecoration.none),
          child: Container(
            key: const ValueKey('ny2027_dialog_card'),
            margin: const EdgeInsets.symmetric(horizontal: 26),
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(28),
              border: isDark
                  ? Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 0.8,
                    )
                  : null,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 36,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Minimalist champagne-gold 2027 pill badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(color: badgeBorder, width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badgeFg,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          '2027',
                          style: TextStyle(
                            color: badgeFg,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.2,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badgeFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Happy New Year 2027',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: titleFg,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Wishing you a year filled with great music, fresh energy, and good moments. Thank you for being part of the VYRA journey.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: bodyFg,
                      fontSize: 14,
                      height: 1.48,
                      fontWeight: FontWeight.w400,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Transform(
                    transform: Matrix4.skewX(-0.08),
                    alignment: Alignment.center,
                    child: Text(
                      '— Aashu · VYRA',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: signFg,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  // ONLY ONE full-width rounded primary pill button: Celebrate!
                  VyraPressScale(
                    pressedScale: 0.96,
                    onTap: onCelebrate,
                    child: Container(
                      key: const ValueKey('ny2027_celebrate_btn'),
                      width: double.infinity,
                      height: 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: primaryBg,
                        borderRadius: BorderRadius.circular(25),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? 0.25 : 0.16),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Text(
                        'Celebrate',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: primaryFg,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen pure-Dart 60/120fps non-skippable Fireworks Celebration (~4.8s).
/// Uses VYRA's chromatic palette, pre-generated seeded shells, zero audio
/// interruption, subtle haptic burst pulses, and absorbs ALL taps.
class NewYear2027FireworksOverlay extends StatefulWidget {
  const NewYear2027FireworksOverlay({
    super.key,
    required this.onFinished,
  });

  final VoidCallback onFinished;

  @override
  State<NewYear2027FireworksOverlay> createState() =>
      _NewYear2027FireworksOverlayState();
}

class _NewYear2027FireworksOverlayState
    extends State<NewYear2027FireworksOverlay>
    with SingleTickerProviderStateMixin {
  static const int _totalMs = 4800;
  static const List<Color> _palette = [
    Color(0xFFFFD666), // Champagne Gold
    Color(0xFFFFFFFF), // Crisp Warm White
    Color(0xFF00D8FF), // Electric Aqua-Cyan
    Color(0xFFFF2D78), // Vibrant Magenta-Pink
    Color(0xFF3B82F6), // Cobalt Blue
  ];

  late final AnimationController _controller;
  late final List<_FireworkShell> _shells;
  late final List<_AmbientEmber> _embers;
  final Set<int> _hapticsFired = <int>{};
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _buildChoreography();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _totalMs),
    )
      ..addListener(_checkHaptics)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finishOnce();
      })
      ..forward();
  }

  void _buildChoreography() {
    final rng = math.Random(20270101);
    final specs = <(double launch, double sx, double tx, double ty, int count, double speed, Color c1, Color c2, bool haptic)>[
      // Opening volley (5 rockets: 0.25s – 1.85s)
      (0.25, 0.20, 0.22, 0.26, 46, 0.20, _palette[0], _palette[1], true),
      (0.55, 0.80, 0.78, 0.22, 48, 0.22, _palette[2], _palette[1], false),
      (0.92, 0.48, 0.50, 0.19, 54, 0.24, _palette[3], _palette[0], true),
      (1.28, 0.26, 0.29, 0.34, 44, 0.19, _palette[4], _palette[2], false),
      (1.62, 0.74, 0.71, 0.31, 46, 0.21, _palette[0], _palette[3], true),
      // Grand finale volley (3 wide bursts: 1.95s – 3.05s)
      (1.98, 0.22, 0.23, 0.21, 58, 0.27, _palette[3], _palette[1], true),
      (2.28, 0.50, 0.50, 0.24, 62, 0.30, _palette[0], _palette[1], true),
      (2.58, 0.78, 0.77, 0.20, 58, 0.27, _palette[2], _palette[4], false),
    ];

    _shells = [
      for (var i = 0; i < specs.length; i++)
        _FireworkShell.generate(
          index: i,
          rng: rng,
          launchSec: specs[i].$1,
          startX: specs[i].$2,
          targetX: specs[i].$3,
          targetY: specs[i].$4,
          sparkCount: specs[i].$5,
          burstSpeed: specs[i].$6,
          primary: specs[i].$7,
          secondary: specs[i].$8,
          triggerHaptic: specs[i].$9,
        ),
    ];

    _embers = List.generate(42, (_) {
      return _AmbientEmber(
        x: rng.nextDouble(),
        startY: rng.nextDouble() * 0.55,
        driftX: (rng.nextDouble() - 0.5) * 0.04,
        fallSpeed: 0.04 + rng.nextDouble() * 0.06,
        radius: 1.2 + rng.nextDouble() * 1.6,
        phase: rng.nextDouble() * math.pi * 2,
        color: rng.nextDouble() < 0.72 ? _palette[0] : _palette[1],
      );
    });
  }

  void _checkHaptics() {
    if (_finished) return;
    final sec = _controller.value * (_totalMs / 1000.0);
    for (final s in _shells) {
      if (!s.triggerHaptic || _hapticsFired.contains(s.index)) continue;
      if (sec >= s.burstSec) {
        _hapticsFired.add(s.index);
        if (s.index >= 6) {
          unawaited(HapticFeedback.mediumImpact());
        } else {
          unawaited(HapticFeedback.lightImpact());
        }
      }
    }
  }

  void _finishOnce() {
    if (_finished) return;
    _finished = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _controller.removeListener(_checkHaptics);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: const ValueKey('ny2027_fireworks_overlay'),
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          // Strictly non-skippable: absorbs all taps without dismissing or leaking!
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: SizedBox.expand(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final ms = _controller.value * _totalMs;
                final sec = ms / 1000.0;

                // Night sky veil: fade in 0..280ms, hold, fade out 4150..4800ms
                final veilIn =
                    Curves.easeOut.transform((ms / 280.0).clamp(0.0, 1.0));
                final veilOut = ms <= 4150.0
                    ? 1.0
                    : 1.0 -
                        Curves.easeInCubic
                            .transform(((ms - 4150.0) / 650.0).clamp(0.0, 1.0));
                final overallAlpha = (veilIn * veilOut).clamp(0.0, 1.0);

                // Slanted typography reveal: 1650ms -> 2150ms spring-like ease, hold, fade out 4150..4800ms
                final textInRaw = ((ms - 1650.0) / 500.0).clamp(0.0, 1.0);
                final textIn = Curves.easeOutBack.transform(textInRaw);
                final textOpacity =
                    (Curves.easeOut.transform(textInRaw) * veilOut)
                        .clamp(0.0, 1.0);
                final driftScale =
                    1.0 + 0.03 * (((ms - 2150.0) / 2000.0).clamp(0.0, 1.0));
                final textScale = (0.78 + 0.22 * textIn) * driftScale;
                final textDy =
                    18.0 * (1.0 - Curves.easeOutCubic.transform(textInRaw));

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Obsidian night sky veil (makes fireworks pop even over Light Mode!)
                    ColoredBox(
                      color: const Color.fromRGBO(7, 7, 13, 1.0)
                          .withValues(alpha: 0.85 * overallAlpha),
                    ),

                    // Pure-Dart 60/120fps Fireworks Canvas guaranteed full-screen!
                    SizedBox.expand(
                      child: CustomPaint(
                        painter: _FireworksPainter(
                          timeSec: sec,
                          globalAlpha: overallAlpha,
                          shells: _shells,
                          embers: _embers,
                        ),
                      ),
                    ),

                    // Slanted Stylish "Happy New Year 2027" Reveal
                    if (textOpacity > 0.005)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Opacity(
                            opacity: textOpacity,
                            child: Transform.translate(
                              offset: Offset(0, textDy),
                              child: Transform.scale(
                                scale: textScale,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Transform(
                                      transform: Matrix4.skewX(-0.18),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        'HAPPY NEW YEAR',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Color(0xFFFFFFFF),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 3.4,
                                          shadows: [
                                            Shadow(
                                              color: Color(0x66FFD666),
                                              blurRadius: 16,
                                            ),
                                          ],
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: ShaderMask(
                                        blendMode: BlendMode.srcIn,
                                        shaderCallback: (bounds) =>
                                            const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color(0xFFFFF6D6),
                                            Color(0xFFFFD666),
                                            Color(0xFFFF9E2C),
                                          ],
                                        ).createShader(bounds),
                                        child: const Text(
                                          '2027',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 58,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 4.0,
                                            height: 1.05,
                                            shadows: [
                                              Shadow(
                                                color: Color(0x88FFD666),
                                                blurRadius: 24,
                                              ),
                                            ],
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 18,
                                          height: 0.9,
                                          color: Colors.white
                                              .withValues(alpha: 0.45),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          'FROM AASHU · VYRA',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.72),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 2.8,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Container(
                                          width: 18,
                                          height: 0.9,
                                          color: Colors.white
                                              .withValues(alpha: 0.45),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _FireworkSpark {
  const _FireworkSpark({
    required this.vx,
    required this.vy,
    required this.size,
    required this.lifeSec,
    required this.color,
    required this.twinklePhase,
  });

  final double vx;
  final double vy;
  final double size;
  final double lifeSec;
  final Color color;
  final double twinklePhase;
}

class _FireworkShell {
  const _FireworkShell({
    required this.index,
    required this.launchSec,
    required this.burstSec,
    required this.startX,
    required this.targetX,
    required this.targetY,
    required this.primary,
    required this.triggerHaptic,
    required this.sparks,
  });

  final int index;
  final double launchSec;
  final double burstSec;
  final double startX;
  final double targetX;
  final double targetY;
  final Color primary;
  final bool triggerHaptic;
  final List<_FireworkSpark> sparks;

  factory _FireworkShell.generate({
    required int index,
    required math.Random rng,
    required double launchSec,
    required double startX,
    required double targetX,
    required double targetY,
    required int sparkCount,
    required double burstSpeed,
    required Color primary,
    required Color secondary,
    required bool triggerHaptic,
  }) {
    const ascentSec = 0.38;
    final sparks = <_FireworkSpark>[];
    for (var i = 0; i < sparkCount; i++) {
      final angle =
          (i / sparkCount) * math.pi * 2.0 + (rng.nextDouble() - 0.5) * 0.14;
      final ringFactor = (i % 3 == 0)
          ? 0.58 + rng.nextDouble() * 0.16
          : 0.86 + rng.nextDouble() * 0.24;
      final speed = burstSpeed * ringFactor;
      sparks.add(
        _FireworkSpark(
          vx: math.cos(angle) * speed,
          vy: math.sin(angle) * speed * 0.82,
          size: 1.8 + rng.nextDouble() * 1.4,
          lifeSec: 1.15 + rng.nextDouble() * 0.55,
          color: i % 3 == 0 ? secondary : primary,
          twinklePhase: rng.nextDouble() * math.pi * 2.0,
        ),
      );
    }
    return _FireworkShell(
      index: index,
      launchSec: launchSec,
      burstSec: launchSec + ascentSec,
      startX: startX,
      targetX: targetX,
      targetY: targetY,
      primary: primary,
      triggerHaptic: triggerHaptic,
      sparks: sparks,
    );
  }
}

class _AmbientEmber {
  const _AmbientEmber({
    required this.x,
    required this.startY,
    required this.driftX,
    required this.fallSpeed,
    required this.radius,
    required this.phase,
    required this.color,
  });

  final double x;
  final double startY;
  final double driftX;
  final double fallSpeed;
  final double radius;
  final double phase;
  final Color color;
}

class _FireworksPainter extends CustomPainter {
  _FireworksPainter({
    required this.timeSec,
    required this.globalAlpha,
    required this.shells,
    required this.embers,
  });

  final double timeSec;
  final double globalAlpha;
  final List<_FireworkShell> shells;
  final List<_AmbientEmber> embers;

  final Paint _dotPaint = Paint()..isAntiAlias = true;
  final Paint _trailPaint = Paint()
    ..isAntiAlias = true
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    if (globalAlpha <= 0.005 || size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final unit = math.min(w, h);
    const gravity = 0.11;

    // 1. Soft drifting gold/white embers after the opening burst
    if (timeSec > 1.6) {
      final emberWindow = ((timeSec - 1.6) / 0.5).clamp(0.0, 1.0);
      for (final e in embers) {
        final age = timeSec - 1.6;
        final ex =
            (e.x + e.driftX * age + math.sin(age * 1.4 + e.phase) * 0.008) * w;
        final ey = (e.startY + e.fallSpeed * age) * h;
        if (ey > h) continue;
        final twinkle = 0.55 + 0.45 * math.sin(timeSec * 5.0 + e.phase);
        final a = (0.50 * emberWindow * twinkle * globalAlpha).clamp(0.0, 1.0);
        _dotPaint.color = e.color.withValues(alpha: a);
        canvas.drawCircle(Offset(ex, ey), e.radius, _dotPaint);
      }
    }

    // 2. Choreographed ascending rockets & radial bursts (layered low-alpha bloom, zero MaskFilter!)
    for (final shell in shells) {
      if (timeSec < shell.launchSec) continue;

      if (timeSec < shell.burstSec) {
        final p =
            ((timeSec - shell.launchSec) / (shell.burstSec - shell.launchSec))
                .clamp(0.0, 1.0);
        final eased = Curves.easeOutCubic.transform(p);
        final cx = (shell.startX + (shell.targetX - shell.startX) * eased) * w;
        final cy = (0.98 + (shell.targetY - 0.98) * eased) * h;
        final prevP = (p - 0.18).clamp(0.0, 1.0);
        final prevEased = Curves.easeOutCubic.transform(prevP);
        final px =
            (shell.startX + (shell.targetX - shell.startX) * prevEased) * w;
        final py = (0.98 + (shell.targetY - 0.98) * prevEased) * h;

        _trailPaint
          ..color = shell.primary.withValues(alpha: 0.45 * globalAlpha)
          ..strokeWidth = 2.6;
        canvas.drawLine(Offset(px, py), Offset(cx, cy), _trailPaint);

        _dotPaint.color = shell.primary.withValues(alpha: 0.24 * globalAlpha);
        canvas.drawCircle(Offset(cx, cy), 7.5, _dotPaint);
        _dotPaint.color = Colors.white.withValues(alpha: 0.92 * globalAlpha);
        canvas.drawCircle(Offset(cx, cy), 2.4, _dotPaint);
        continue;
      }

      final age = timeSec - shell.burstSec;
      final bx = shell.targetX * w;
      final by = shell.targetY * h;

      if (age < 0.18) {
        final f = 1.0 - age / 0.18;
        _dotPaint.color =
            shell.primary.withValues(alpha: 0.22 * f * globalAlpha);
        canvas.drawCircle(
          Offset(bx, by),
          unit * 0.14 * (1.1 - f * 0.4),
          _dotPaint,
        );
      }

      for (final sp in shell.sparks) {
        if (age >= sp.lifeSec) continue;
        final lifeT = (age / sp.lifeSec).clamp(0.0, 1.0);
        final drag = 1.0 - math.exp(-age * 2.1);
        final dx = sp.vx * unit * (drag * 0.72 + age * 0.16);
        final dy = sp.vy * unit * (drag * 0.72 + age * 0.16) +
            0.5 * gravity * unit * age * age * 2.2;
        final sx = bx + dx;
        final sy = by + dy;

        final tailAge = (age - 0.065).clamp(0.0, sp.lifeSec);
        final tailDrag = 1.0 - math.exp(-tailAge * 2.1);
        final tx = bx + sp.vx * unit * (tailDrag * 0.72 + tailAge * 0.16);
        final ty = by +
            sp.vy * unit * (tailDrag * 0.72 + tailAge * 0.16) +
            0.5 * gravity * unit * tailAge * tailAge * 2.2;

        final twinkle = lifeT > 0.55
            ? (0.52 + 0.48 * math.sin(timeSec * 22.0 + sp.twinklePhase))
            : 1.0;
        final alpha =
            ((1.0 - lifeT * lifeT) * twinkle * globalAlpha).clamp(0.0, 1.0);

        _trailPaint
          ..color = sp.color.withValues(alpha: alpha * 0.48)
          ..strokeWidth = sp.size * 0.85;
        canvas.drawLine(Offset(tx, ty), Offset(sx, sy), _trailPaint);

        _dotPaint.color = sp.color.withValues(alpha: alpha * 0.18);
        canvas.drawCircle(Offset(sx, sy), sp.size * 2.3, _dotPaint);
        _dotPaint.color = sp.color.withValues(alpha: alpha * 0.42);
        canvas.drawCircle(Offset(sx, sy), sp.size * 1.4, _dotPaint);
        _dotPaint.color = Colors.white.withValues(alpha: alpha * 0.92);
        canvas.drawCircle(Offset(sx, sy), sp.size * 0.65, _dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FireworksPainter old) =>
      old.timeSec != timeSec || old.globalAlpha != globalAlpha;
}
