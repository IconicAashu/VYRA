import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_ui_providers.dart';

/// Punchy **5-Beat After Effects–Style VFX Opening Sequence** (`1820ms`,
/// 60/120fps, zero `BackdropFilter`, tight `RepaintBoundary`):
///
/// 1. **Anamorphic Flare Ignition (`0.00 -> 0.22`)**: horizontal light-streak
///    flare whips across center, collapses into a bright node, and fires an
///    expanding shockwave ring + radial spark dust.
/// 2. **Logo Slam + Chromatic Glitch Lock (`0.16 -> 0.44`)**: real **VYRA**
///    beamed-note mark (`assets/images/vyra_splash_logo.png`) slams in with
///    overshoot (`1.55x -> 0.94x -> 1.0x`), RGB chromatic-aberration split,
///    and diagonal glint sweep.
/// 3. **Letter-by-Letter Kinetic Write-On (`0.36 -> 0.76`)**: `V` → `Y` → `R`
///    → `A` slice upward from a crisp baseline mask with tracking compression,
///    kinetic light cursor, micro-sparks, chrome sheen sweep, and `BY AASHU`.
/// 4. **Crisp Hero Hold (`0.76 -> 0.85`)**: dying coral-white ambient halo.
/// 5. **Zoom-Through Iris Reveal (`0.85 -> 1.00`)**: subtle `1.0 -> 1.12`
///    camera push + expanding radial iris unmasking Home / Welcome seamlessly.
class VyraSplashReveal extends ConsumerStatefulWidget {
  const VyraSplashReveal({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1820),
  });

  final Widget child;
  final Duration duration;

  @override
  ConsumerState<VyraSplashReveal> createState() => _VyraSplashRevealState();
}

class _VyraSplashRevealState extends ConsumerState<VyraSplashReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _startTimer;
  bool _dockTriggered = false;
  bool _finished = false;
  bool _checkedReducedMotion = false;

  static const _letters = ['V', 'Y', 'R', 'A'];
  static const _sparks = <_SparkSeed>[
    _SparkSeed(angle: 0.12, dist: 94, size: 2.2, speed: 1.05),
    _SparkSeed(angle: 0.68, dist: 122, size: 1.6, speed: 0.82),
    _SparkSeed(angle: 1.18, dist: 86, size: 2.5, speed: 1.15),
    _SparkSeed(angle: 1.84, dist: 112, size: 1.8, speed: 0.92),
    _SparkSeed(angle: 2.38, dist: 98, size: 2.0, speed: 1.10),
    _SparkSeed(angle: 2.94, dist: 128, size: 1.5, speed: 0.78),
    _SparkSeed(angle: 3.42, dist: 88, size: 2.3, speed: 1.08),
    _SparkSeed(angle: 4.02, dist: 116, size: 1.7, speed: 0.95),
    _SparkSeed(angle: 4.62, dist: 102, size: 2.1, speed: 1.12),
    _SparkSeed(angle: 5.18, dist: 126, size: 1.5, speed: 0.85),
    _SparkSeed(angle: 5.74, dist: 92, size: 2.4, speed: 1.02),
    _SparkSeed(angle: 6.12, dist: 108, size: 1.7, speed: 0.90),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )
      ..addListener(_onTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _revealDockNow();
          setState(() => _finished = true);
        }
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_finished) return;
      if (!_dockTriggered) {
        ref.read(splashDockRevealProvider.notifier).setRevealed(false);
      }
      _startTimer = Timer(const Duration(milliseconds: 24), () {
        if (mounted && !_finished) _controller.forward(from: 0.0);
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedReducedMotion) {
      _checkedReducedMotion = true;
      if (MediaQuery.disableAnimationsOf(context)) {
        _finished = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _revealDockNow();
        });
      }
    }
  }

  void _revealDockNow() {
    if (!_dockTriggered && mounted) {
      _dockTriggered = true;
      ref.read(splashDockRevealProvider.notifier).setRevealed(true);
    }
  }

  void _onTick() {
    if (!_dockTriggered && _controller.value >= 0.84) {
      _revealDockNow();
    }
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// Snappy After Effects overshoot settle (`1.55 -> 0.94 -> 1.0`).
  static double _slamScale(double t) {
    if (t <= 0.0) return 1.55;
    if (t >= 1.0) return 1.0;
    if (t < 0.62) {
      final k = Curves.easeOutExpo.transform(t / 0.62);
      return ui.lerpDouble(1.55, 0.94, k)!;
    }
    final k = Curves.easeOutBack.transform((t - 0.62) / 0.38);
    return ui.lerpDouble(0.94, 1.0, k.clamp(0.0, 1.08))!;
  }

  /// Decaying micro-amplitude sinusoidal horizontal chromatic offset.
  static double _chromaticOffset(double t, double maxPx) {
    if (t <= 0.0 || t >= 1.0) return 0.0;
    final decay = math.pow(1.0 - t, 2.2).toDouble();
    final wave = math.cos(t * math.pi * 5.0);
    return maxPx * decay * wave;
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) return widget.child;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF000000) : const Color(0xFFF4F3F0);
    final fgColor = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF141416);
    final subColor = isDark ? const Color(0xFF8E8E98) : const Color(0xFF6C6B70);
    final cyanChroma =
        isDark ? const Color(0xFF6BE5FF) : const Color(0xFF3A6EE8);
    final coralChroma =
        isDark ? const Color(0xFFFF5C6C) : const Color(0xFFE04B5A);

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        IgnorePointer(
          child: RepaintBoundary(
            child: Material(
              type: MaterialType.transparency,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final t = _controller.value;

                  // Beat 1: Anamorphic flare ignition & shockwave (0.00..0.24)
                  final flareT = (t / 0.24).clamp(0.0, 1.0);
                  final ringT = ((t - 0.07) / 0.30).clamp(0.0, 1.0);

                  // Beat 2: Logo slam + chromatic glitch lock (0.16..0.44)
                  final logoInT = ((t - 0.16) / 0.22).clamp(0.0, 1.0);
                  final logoScale = _slamScale(logoInT);
                  final logoOpacity =
                      Curves.easeOutCubic.transform((logoInT * 1.6).clamp(0.0, 1.0));
                  final logoGlitchT = ((t - 0.16) / 0.20).clamp(0.0, 1.0);
                  final logoSplitX = _chromaticOffset(logoGlitchT, 12.0);
                  final glintT = ((t - 0.26) / 0.18).clamp(0.0, 1.0);

                  // Slide logo from dead-center into horizontal lockup (0.34..0.52)
                  final lockupSlideT = Curves.easeInOutCubic.transform(
                    ((t - 0.34) / 0.18).clamp(0.0, 1.0),
                  );
                  final logoSize = ui.lerpDouble(64.0, 44.0, lockupSlideT)!;
                  final logoShiftX = ui.lerpDouble(0.0, -76.0, lockupSlideT)!;

                  // Beat 3: Letter-by-letter kinetic write-on (0.38..0.72)
                  final wordTrackT = Curves.easeOutCubic.transform(
                    ((t - 0.38) / 0.34).clamp(0.0, 1.0),
                  );
                  final tracking = ui.lerpDouble(11.0, 5.2, wordTrackT)!;
                  final cursorT = ((t - 0.38) / 0.30).clamp(0.0, 1.0);
                  final shineT = ((t - 0.68) / 0.14).clamp(0.0, 1.0);
                  final subT = Curves.easeOutCubic.transform(
                    ((t - 0.65) / 0.14).clamp(0.0, 1.0),
                  );

                  // Beat 4: Soft dying ambient coral-white energy halo
                  final haloAlpha = (t < 0.16)
                      ? 0.0
                      : (t < 0.45)
                          ? ui.lerpDouble(0.0, isDark ? 0.28 : 0.16, (t - 0.16) / 0.29)!
                          : ui.lerpDouble(isDark ? 0.28 : 0.16, 0.0, ((t - 0.45) / 0.45).clamp(0.0, 1.0))!;

                  // Beat 5: Zoom-through iris reveal (0.85..1.00)
                  final exitT = Curves.easeInCubic.transform(
                    ((t - 0.85) / 0.15).clamp(0.0, 1.0),
                  );
                  final exitScale = ui.lerpDouble(1.0, 1.12, exitT)!;
                  final lockupOpacity = (1.0 - exitT).clamp(0.0, 1.0);

                  return Stack(
                    key: const ValueKey('splash_vfx_overlay'),
                    fit: StackFit.expand,
                    children: [
                      // Expanding radial iris cutout unmasking Home/Welcome seamlessly
                      ClipPath(
                        clipper: _IrisRevealClipper(progress: exitT),
                        child: ColoredBox(
                          color: bgColor,
                          child: CustomPaint(
                            key: const ValueKey('splash_vfx_backdrop_painter'),
                            painter: _VfxEnergyPainter(
                              flareProgress: flareT,
                              ringProgress: ringT,
                              haloAlpha: haloAlpha,
                              cursorProgress: cursorT,
                              wordRevealActive: t >= 0.38 && t <= 0.72,
                              sparks: _sparks,
                              isDark: isDark,
                              fgColor: fgColor,
                              cyanColor: cyanChroma,
                              coralColor: coralChroma,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),

                      // Foreground VFX Lockup ([Real VYRA Logo] + Kinetic V · Y · R · A + BY AASHU)
                      Center(
                        child: Opacity(
                          opacity: lockupOpacity,
                          child: Transform.scale(
                            scale: exitScale,
                            child: SizedBox(
                              width: 260,
                              height: 112,
                              child: Stack(
                                alignment: Alignment.center,
                                clipBehavior: Clip.none,
                                children: [
                                  // Real VYRA beamed-note logo mark with RGB glitch slam & glint
                                  if (logoInT > 0.0)
                                    Transform.translate(
                                      offset: Offset(logoShiftX, -4.0),
                                      child: Transform.scale(
                                        scale: logoScale,
                                        child: Opacity(
                                          opacity: logoOpacity,
                                          child: _ChromaticLogoMark(
                                            key: const ValueKey(
                                              'splash_vfx_logo_mark',
                                            ),
                                            size: logoSize,
                                            fgColor: fgColor,
                                            cyanColor: cyanChroma,
                                            coralColor: coralChroma,
                                            splitOffsetX: logoSplitX,
                                            glintProgress: glintT,
                                          ),
                                        ),
                                      ),
                                    ),

                                  // Kinetic letter-by-letter V · Y · R · A write-on
                                  if (t >= 0.36)
                                    Positioned(
                                      left: 108,
                                      right: 0,
                                      top: 0,
                                      bottom: 8,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Stack(
                                          alignment: Alignment.centerLeft,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                for (var i = 0;
                                                    i < _letters.length;
                                                    i++)
                                                  _KineticLetter(
                                                    key: ValueKey(
                                                      'splash_letter_${_letters[i]}',
                                                    ),
                                                    letter: _letters[i],
                                                    progress: ((t -
                                                                (0.38 +
                                                                    i * 0.052)) /
                                                            0.15)
                                                        .clamp(0.0, 1.0),
                                                    isLast: i == 3,
                                                    rightGap:
                                                        i == 3 ? 0.0 : tracking,
                                                    fgColor: fgColor,
                                                    cyanColor: cyanChroma,
                                                    coralColor: coralChroma,
                                                  ),
                                              ],
                                            ),
                                            // Sleek angled chrome sheen sweep once wordmark completes
                                            if (shineT > 0.0 && shineT < 1.0)
                                              Positioned.fill(
                                                child: IgnorePointer(
                                                  child: CustomPaint(
                                                    painter: _ChromeSheenPainter(
                                                      progress: shineT,
                                                      isDark: isDark,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),

                                  // Tiny muted tracked BY AASHU subtitle
                                  if (subT > 0.01)
                                    Positioned(
                                      bottom: 10,
                                      left: 0,
                                      right: 0,
                                      child: Opacity(
                                        opacity: subT,
                                        child: Transform.translate(
                                          offset: Offset(0, (1.0 - subT) * 6.0),
                                          child: Text(
                                            'BY AASHU',
                                            textAlign: TextAlign.center,
                                            maxLines: 1,
                                            style: TextStyle(
                                              color: subColor,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 3.6,
                                              height: 1.0,
                                              decoration: TextDecoration.none,
                                            ),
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
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChromaticLogoMark extends StatelessWidget {
  const _ChromaticLogoMark({
    super.key,
    required this.size,
    required this.fgColor,
    required this.cyanColor,
    required this.coralColor,
    required this.splitOffsetX,
    required this.glintProgress,
  });

  final double size;
  final Color fgColor;
  final Color cyanColor;
  final Color coralColor;
  final double splitOffsetX;
  final double glintProgress;

  Widget _tintedMark(Color color, double opacity) => Opacity(
        opacity: opacity,
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
          child: Image.asset(
            'assets/images/vyra_splash_logo.png',
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final showSplit = splitOffsetX.abs() > 0.3;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (showSplit) ...[
            Transform.translate(
              offset: Offset(-splitOffsetX, 0),
              child: _tintedMark(cyanColor, 0.72),
            ),
            Transform.translate(
              offset: Offset(splitOffsetX, 0),
              child: _tintedMark(coralColor, 0.72),
            ),
          ],
          _tintedMark(fgColor, 1.0),
          if (glintProgress > 0.0 && glintProgress < 1.0)
            Positioned.fill(
              child: IgnorePointer(
                child: ClipRect(
                  child: CustomPaint(
                    painter: _ChromeSheenPainter(
                      progress: glintProgress,
                      isDark: fgColor.computeLuminance() > 0.5,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _KineticLetter extends StatelessWidget {
  const _KineticLetter({
    super.key,
    required this.letter,
    required this.progress,
    required this.isLast,
    required this.rightGap,
    required this.fgColor,
    required this.cyanColor,
    required this.coralColor,
  });

  final String letter;
  final double progress;
  final bool isLast;
  final double rightGap;
  final Color fgColor;
  final Color cyanColor;
  final Color coralColor;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0.001) {
      return Padding(
        padding: EdgeInsets.only(right: rightGap),
        child: Opacity(
          opacity: 0.0,
          child: Text(
            letter,
            style: TextStyle(
              color: fgColor,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              height: 1.0,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      );
    }

    final ease = Curves.easeOutExpo.transform(progress);
    final dy = (1.0 - ease) * 28.0;
    final scaleY = ui.lerpDouble(isLast ? 1.24 : 1.18, 1.0, ease)!;
    final chromaDx = progress < 0.7
        ? (1.0 - (progress / 0.7)) * (isLast ? 4.5 : 3.2)
        : 0.0;

    final baseStyle = TextStyle(
      color: fgColor,
      fontSize: 32,
      fontWeight: FontWeight.w800,
      height: 1.0,
      decoration: TextDecoration.none,
    );

    return Padding(
      padding: EdgeInsets.only(right: rightGap),
      child: ClipRect(
        child: SizedBox(
          height: 36,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (chromaDx > 0.25) ...[
                Transform.translate(
                  offset: Offset(-chromaDx, dy),
                  child: Transform.scale(
                    scaleY: scaleY,
                    child: Text(
                      letter,
                      style: baseStyle.copyWith(
                        color: cyanColor.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: Offset(chromaDx, dy),
                  child: Transform.scale(
                    scaleY: scaleY,
                    child: Text(
                      letter,
                      style: baseStyle.copyWith(
                        color: coralColor.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ),
              ],
              Transform.translate(
                offset: Offset(0, dy),
                child: Transform.scale(
                  scaleY: scaleY,
                  child: Opacity(
                    opacity: (progress * 1.8).clamp(0.0, 1.0),
                    child: Text(letter, style: baseStyle),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SparkSeed {
  const _SparkSeed({
    required this.angle,
    required this.dist,
    required this.size,
    required this.speed,
  });

  final double angle;
  final double dist;
  final double size;
  final double speed;
}

class _VfxEnergyPainter extends CustomPainter {
  const _VfxEnergyPainter({
    required this.flareProgress,
    required this.ringProgress,
    required this.haloAlpha,
    required this.cursorProgress,
    required this.wordRevealActive,
    required this.sparks,
    required this.isDark,
    required this.fgColor,
    required this.cyanColor,
    required this.coralColor,
  });

  final double flareProgress;
  final double ringProgress;
  final double haloAlpha;
  final double cursorProgress;
  final bool wordRevealActive;
  final List<_SparkSeed> sparks;
  final bool isDark;
  final Color fgColor;
  final Color cyanColor;
  final Color coralColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Subtle dying ambient energy halo behind lockup
    if (haloAlpha > 0.005) {
      final haloRect = Rect.fromCircle(center: center, radius: 155);
      canvas.drawCircle(
        center,
        155,
        Paint()
          ..shader = RadialGradient(
            colors: [
              coralColor.withValues(alpha: haloAlpha),
              cyanColor.withValues(alpha: haloAlpha * 0.28),
              Colors.transparent,
            ],
            stops: const [0.0, 0.50, 1.0],
          ).createShader(haloRect),
      );
    }

    // Beat 1: Horizontal anamorphic light-streak flare
    if (flareProgress > 0.0 && flareProgress < 1.0) {
      final double widthFactor;
      final double alpha;
      if (flareProgress < 0.45) {
        final k = Curves.easeOutExpo.transform(flareProgress / 0.45);
        widthFactor = k;
        alpha = ui.lerpDouble(0.3, 1.0, k)!;
      } else {
        final k = Curves.easeInCubic.transform((flareProgress - 0.45) / 0.55);
        widthFactor = (1.0 - k * 0.96).clamp(0.04, 1.0);
        alpha = (1.0 - k).clamp(0.0, 1.0);
      }

      final halfW = (size.width * 0.48) * widthFactor;
      final lineRect = Rect.fromCenter(
        center: center,
        width: math.max(8.0, halfW * 2),
        height: 4.0,
      );
      canvas.drawRect(
        lineRect,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.transparent,
              cyanColor.withValues(alpha: alpha * 0.72),
              fgColor.withValues(alpha: alpha),
              coralColor.withValues(alpha: alpha * 0.72),
              Colors.transparent,
            ],
            stops: const [0.0, 0.25, 0.50, 0.75, 1.0],
          ).createShader(lineRect),
      );
      // Hot center ignition node
      canvas.drawCircle(
        center,
        3.5 + (1.0 - widthFactor) * 4.5,
        Paint()..color = fgColor.withValues(alpha: alpha * 0.90),
      );
    }

    // Beat 1: Expanding thin energy shockwave ring + radial spark dust
    if (ringProgress > 0.0 && ringProgress < 1.0) {
      final ease = Curves.easeOutCubic.transform(ringProgress);
      final ringAlpha = (1.0 - ease).clamp(0.0, 1.0);
      final radius = 16.0 + ease * 138.0;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (2.4 * (1.0 - ease)).clamp(0.5, 2.4)
          ..color = (isDark ? fgColor : coralColor)
              .withValues(alpha: ringAlpha * (isDark ? 0.52 : 0.40)),
      );

      // Radial spark dust particles with drag decay
      for (final s in sparks) {
        final d = s.dist * Curves.easeOutQuart.transform((ringProgress * s.speed).clamp(0.0, 1.0));
        final pos = center + Offset(math.cos(s.angle) * d, math.sin(s.angle) * d);
        final pAlpha = (ringAlpha * 0.85).clamp(0.0, 1.0);
        canvas.drawCircle(
          pos,
          s.size * (1.0 - ease * 0.45),
          Paint()
            ..color = (s.angle > 3.1 ? coralColor : cyanColor)
                .withValues(alpha: pAlpha),
        );
      }
    }

    // Beat 3: Thin glowing kinetic light cursor sweeping with V · Y · R · A
    if (wordRevealActive && cursorProgress > 0.0 && cursorProgress < 1.0) {
      final cx = (size.width / 2) - 26.0 + cursorProgress * 144.0;
      final cy = (size.height / 2) - 4.0;
      final cAlpha = math.sin(cursorProgress * math.pi).clamp(0.0, 1.0);
      canvas.drawLine(
        Offset(cx, cy - 22),
        Offset(cx, cy + 20),
        Paint()
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..color = coralColor.withValues(alpha: cAlpha * 0.90),
      );
      canvas.drawCircle(
        Offset(cx, cy - 22),
        2.0,
        Paint()..color = fgColor.withValues(alpha: cAlpha * 0.95),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _VfxEnergyPainter old) =>
      old.flareProgress != flareProgress ||
      old.ringProgress != ringProgress ||
      old.haloAlpha != haloAlpha ||
      old.cursorProgress != cursorProgress ||
      old.wordRevealActive != wordRevealActive ||
      old.isDark != isDark;
}

class _ChromeSheenPainter extends CustomPainter {
  const _ChromeSheenPainter({
    required this.progress,
    required this.isDark,
  });

  final double progress;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final x = ui.lerpDouble(-size.width * 0.35, size.width * 1.25, progress)!;
    final bandW = size.width * 0.28;
    final rect = Rect.fromLTWH(x - bandW / 2, 0, bandW, size.height);
    final path = Path()
      ..moveTo(rect.left + 10, rect.top)
      ..lineTo(rect.right + 10, rect.top)
      ..lineTo(rect.right - 10, rect.bottom)
      ..lineTo(rect.left - 10, rect.bottom)
      ..close();
    final sheenColor = isDark ? Colors.white : const Color(0xFFFFFFFF);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [
            sheenColor.withValues(alpha: 0.0),
            sheenColor.withValues(alpha: isDark ? 0.42 : 0.65),
            sheenColor.withValues(alpha: 0.0),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _ChromeSheenPainter old) =>
      old.progress != progress || old.isDark != isDark;
}

class _IrisRevealClipper extends CustomClipper<Path> {
  const _IrisRevealClipper({required this.progress});

  final double progress;

  @override
  Path getClip(Size size) {
    final full = Path()..addRect(Offset.zero & size);
    if (progress <= 0.001) return full;
    final maxR = math.sqrt(
          size.width * size.width + size.height * size.height,
        ) *
        0.58;
    final hole = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width / 2, size.height / 2),
          radius: maxR * progress,
        ),
      );
    return Path.combine(PathOperation.difference, full, hole);
  }

  @override
  bool shouldReclip(covariant _IrisRevealClipper old) =>
      old.progress != progress;
}
