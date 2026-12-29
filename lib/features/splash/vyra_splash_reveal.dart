import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/vyra_ui_providers.dart';

/// Seamless 4-stage optical prism launch splash reveal (`1420ms`):
/// - Starts clock ONLY after Flutter's first visible frame (`addPostFrameCallback`
///   + `60ms` delay) so Stage 1's calm logo hold & specular sheen ALWAYS play!
/// - Outer backdrop matches Android `LaunchTheme` (`#F4F5F7` light / `#0B0B0F` dark)
///   with ZERO red launcher icon flash and ZERO giant grey note lingering over Home!
/// - Stage 1 (`0–460ms`): Calm centered transparent `116×116` VYRA logo + diagonal
///   specular gloss sweep (`140–460ms`) + sleek slanted `"VYRA"` / `"by Aashu"` lockup.
/// - Stage 2 (`460–1080ms`): Translucent milky outer veil with crystal-clear circular
///   cutout revealing live `HomeScreen`, 3 tightly-nested concentric prism rings
///   (`#FF2D78`, `#2563EB`, `#00D8FF` + white core hairline). Logo softly fades &
///   exits early (`scale 1.0 -> 1.18`, `alpha 1.0 -> 0.0`) and bottom branding clears
///   early (`p: 0.25 -> 0.55`) so NOTHING ever clutters `Home` cards!
/// - Stage 3 (`920–1420ms`): Triggers [splashDockRevealProvider] right as the rings
///   sweep off the bottom edge so Nav Dock & Mini-Player bounce up cleanly!
class VyraSplashReveal extends ConsumerStatefulWidget {
  const VyraSplashReveal({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1420),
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
  bool _didPrecache = false;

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

    // Wait until Flutter's clean radial splash frame is visibly painted before starting the clock!
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_dockTriggered) {
        ref.read(splashDockRevealProvider.notifier).setRevealed(false);
      }
      _startTimer = Timer(const Duration(milliseconds: 60), () {
        if (mounted) _controller.forward(from: 0.0);
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didPrecache) {
      _didPrecache = true;
      precacheImage(
        const AssetImage('assets/images/vyra_splash_logo.png'),
        context,
      ).catchError((_) {});
    }
  }

  void _revealDockNow() {
    if (!_dockTriggered && mounted) {
      _dockTriggered = true;
      ref.read(splashDockRevealProvider.notifier).setRevealed(true);
    }
  }

  void _onTick() {
    final ms = _controller.value * widget.duration.inMilliseconds;
    // Trigger bouncy dock & mini-player entrance right as prism rings clear bottom (~920ms).
    if (!_dockTriggered && ms >= 920) {
      _revealDockNow();
    }
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) return widget.child;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final logoColor = isDark ? Colors.white : const Color(0xFF0E0E12);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Live Home screen mounted underneath from frame 0.
        widget.child,

        // Pure optical splash reveal overlay (unmounted once completed).
        IgnorePointer(
          child: Material(
            type: MaterialType.transparency,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final ms = _controller.value * widget.duration.inMilliseconds;

                // Stage 1: Diagonal specular gloss sweep clipped to logo alpha (140..460ms).
                final glossT = ((ms - 140.0) / 320.0).clamp(0.0, 1.0);

                // Stage 2: Expanding prism reveal progress p (460..1080ms).
                final pRaw = ((ms - 460.0) / 620.0).clamp(0.0, 1.0);
                final p = Curves.easeInOutCubic.transform(pRaw);

                // Outer milky translucent veil softens smoothly 1.0 -> 0.78 -> 0.56.
                final double veilOpacity;
                if (pRaw <= 0.0) {
                  veilOpacity = 1.0;
                } else if (p < 0.5) {
                  veilOpacity = 1.0 - (p / 0.5) * 0.22;
                } else {
                  veilOpacity = 0.78 - ((p - 0.5) / 0.5) * 0.22;
                }
                final veilExit = ((ms - 1080.0) / 220.0).clamp(0.0, 1.0);
                final effectiveVeilOpacity =
                    (veilOpacity * (1.0 - veilExit)).clamp(0.0, 1.0);

                // Clean early logo exit (NO giant grey note sitting over Home cards!).
                final logoExitT = (pRaw / 0.34).clamp(0.0, 1.0);
                final logoScale =
                    1.0 + 0.18 * Curves.easeOutCubic.transform(logoExitT);
                final logoOpacity =
                    (1.0 - Curves.easeInCubic.transform(logoExitT))
                        .clamp(0.0, 1.0);

                // Bottom branding fades cleanly BEFORE the ring reaches lower cards (pRaw: 0.25 -> 0.55).
                final brandingFade =
                    (1.0 - ((pRaw - 0.25) / 0.30).clamp(0.0, 1.0))
                        .clamp(0.0, 1.0);

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final size = constraints.biggest;
                    final center = Offset(size.width / 2, size.height / 2);
                    final diagonal = math.sqrt(
                      size.width * size.width + size.height * size.height,
                    );
                    final holeRadius = p * diagonal * 0.62;

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // 1. Translucent milky outer veil matching Android LaunchTheme (#F4F5F7 / #0B0B0F).
                        if (effectiveVeilOpacity > 0.005)
                          Opacity(
                            opacity: effectiveVeilOpacity,
                            child: ClipPath(
                              clipper: _InverseCircleClipper(
                                center: center,
                                radius: holeRadius,
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    center: Alignment.center,
                                    radius: 0.92,
                                    colors: isDark
                                        ? const [
                                            Color(0xFF14141C),
                                            Color(0xFF0B0B0F),
                                          ]
                                        : const [
                                            Color(0xFFFAFAFC),
                                            Color(0xFFF4F5F7),
                                          ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                        // 2. Refined slanted lockup: "VYRA" / "by Aashu" (clears early before ring).
                        if (brandingFade > 0.01)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: bottomPad + 40,
                            child: Opacity(
                              opacity: brandingFade,
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Transform(
                                      transform: Matrix4.skewX(-0.18),
                                      alignment: Alignment.center,
                                      child: Text(
                                        'VYRA',
                                        style: TextStyle(
                                          fontSize: 28,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 3.2,
                                          height: 1.0,
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF111114),
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Transform(
                                      transform: Matrix4.skewX(-0.14),
                                      alignment: Alignment.center,
                                      child: Text(
                                        'by Aashu',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 1.8,
                                          height: 1.0,
                                          color: isDark
                                              ? const Color(0xFFB4B4C2)
                                              : const Color(0xFF5A5A66),
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                        // 3. Calm centered 116×116 transparent VYRA logo (sheen + clean early exit).
                        if (logoOpacity > 0.01)
                          Center(
                            child: Opacity(
                              opacity: logoOpacity,
                              child: Transform.scale(
                                scale: logoScale,
                                child: _TransparentSplashLogo(
                                  color: logoColor,
                                  glossProgress: pRaw <= 0.0 ? glossT : 0.0,
                                ),
                              ),
                            ),
                          ),

                        // 4. Exact 3-ring concentric optical RGB/Prism chromatic dispersion edge.
                        if (pRaw > 0.0 && pRaw < 1.0)
                          SizedBox.expand(
                            child: CustomPaint(
                              key: const ValueKey('splash_triple_prism_rings'),
                              painter: _TriplePrismRingPainter(
                                center: center,
                                radius: holeRadius,
                                progress: pRaw,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _TransparentSplashLogo extends StatelessWidget {
  const _TransparentSplashLogo({
    required this.color,
    required this.glossProgress,
  });

  final Color color;
  final double glossProgress;

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox.square(
      dimension: 116,
      child: ColorFiltered(
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        child: Image.asset(
          'assets/images/vyra_splash_logo.png',
          width: 116,
          height: 116,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const CustomPaint(
            painter: _SplashDoubleNoteFallbackPainter(color: Colors.white),
          ),
        ),
      ),
    );

    if (glossProgress <= 0.0 || glossProgress >= 1.0) {
      return mark;
    }

    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (rect) {
        final shift = -1.35 + glossProgress * 2.7;
        return LinearGradient(
          begin: Alignment(shift - 0.36, shift - 0.36),
          end: Alignment(shift + 0.36, shift + 0.36),
          colors: [
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: 0.78),
            Colors.white.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(rect);
      },
      child: mark,
    );
  }
}

class _InverseCircleClipper extends CustomClipper<Path> {
  const _InverseCircleClipper({
    required this.center,
    required this.radius,
  });

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) {
    final outer = Path()..addRect(Offset.zero & size);
    if (radius <= 0.5) return outer;
    final hole = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    return Path.combine(PathOperation.difference, outer, hole);
  }

  @override
  bool shouldReclip(covariant _InverseCircleClipper old) =>
      old.radius != radius || old.center != center;
}

/// Exact 3-ring concentric RGB/Prism chromatic dispersion perimeter:
/// - Outer (`r + 2.4px`, `2.4px`): Magenta-Pink `#FF2D78`
/// - Middle (`r`, `2.6px`): Electric Cobalt-Blue `#2563EB`
/// - Inner (`r - 2.4px`, `2.2px`): Luminous Aqua-Cyan `#00D8FF`
/// - Specular white core hairline (`r - 0.5px`, `White 40%`, `1.0px`)
class _TriplePrismRingPainter extends CustomPainter {
  const _TriplePrismRingPainter({
    required this.center,
    required this.radius,
    required this.progress,
  });

  final Offset center;
  final double radius;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (radius <= 1.5) return;
    final alpha = progress <= 0.86
        ? 1.0
        : (1.0 - (progress - 0.86) / 0.14).clamp(0.0, 1.0);

    canvas.drawCircle(
      center,
      radius + 2.4,
      Paint()
        ..color = const Color(0xFFFF2D78).withValues(alpha: 0.28 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
    );

    canvas.drawCircle(
      center,
      radius + 2.4,
      Paint()
        ..color = const Color(0xFFFF2D78).withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..isAntiAlias = true,
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF2563EB).withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..isAntiAlias = true,
    );

    if (radius > 2.8) {
      canvas.drawCircle(
        center,
        radius - 2.4,
        Paint()
          ..color = const Color(0xFF00D8FF).withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..isAntiAlias = true,
      );
    }

    if (radius > 1.0) {
      canvas.drawCircle(
        center,
        radius - 0.5,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.40 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..isAntiAlias = true,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TriplePrismRingPainter old) =>
      old.radius != radius || old.progress != progress;
}

/// Crisp bold tilted double eighth-note (♫) vector fallback if image asset is absent.
class _SplashDoubleNoteFallbackPainter extends CustomPainter {
  const _SplashDoubleNoteFallbackPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100.0;
    canvas.save();
    canvas.scale(s, s);

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final stem = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.0
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final beam = Path()
      ..moveTo(31.0, 22.0)
      ..quadraticBezierTo(56.0, 12.0, 79.0, 10.5)
      ..quadraticBezierTo(84.0, 10.0, 84.0, 16.0)
      ..lineTo(84.0, 28.0)
      ..quadraticBezierTo(57.0, 30.0, 31.0, 40.0)
      ..close();
    canvas.drawPath(beam, fill);

    canvas.drawLine(const Offset(35.0, 30.0), const Offset(35.0, 71.0), stem);
    canvas.drawLine(const Offset(79.5, 19.0), const Offset(79.5, 62.0), stem);

    canvas.save();
    canvas.translate(25.5, 74.5);
    canvas.rotate(-0.34);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 28.0, height: 22.0),
      fill,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(70.0, 65.5);
    canvas.rotate(-0.34);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 28.0, height: 22.0),
      fill,
    );
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SplashDoubleNoteFallbackPainter old) =>
      old.color != color;
}
