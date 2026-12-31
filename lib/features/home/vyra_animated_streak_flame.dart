import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Rich, GPU-friendly, isolated live animated flame centerpiece for `Pulse · Activity`.
/// - When `streakDays > 0` (and animations enabled):
///   - Strong breathing ambient coral-orange radial aura (`0.22–0.38` alpha)
///   - 3-layer organic dancing fire (outer body w/ 2 side flicker tongues &
///     swaying tip, out-of-phase middle luminous tongue, warm pulsing inner core)
///   - 7 softly rising glowing ember sparks clipped safely inside bounds
/// - When `streakDays == 0`: calm static muted outline flame with zero flicker.
/// - Streak readout text (`2d`) remains 100% stationary, crisp, and high-contrast.
class VyraAnimatedStreakFlame extends StatefulWidget {
  const VyraAnimatedStreakFlame({
    super.key,
    required this.streakDays,
    required this.width,
    required this.height,
    required this.textSize,
    required this.isDark,
    this.showLabel = true,
  });

  final int streakDays;
  final double width;
  final double height;
  final double textSize;
  final bool isDark;
  final bool showLabel;

  @override
  State<VyraAnimatedStreakFlame> createState() =>
      _VyraAnimatedStreakFlameState();
}

class _VyraAnimatedStreakFlameState extends State<VyraAnimatedStreakFlame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant VyraAnimatedStreakFlame oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  void _syncTicker() {
    final disableAnims = MediaQuery.disableAnimationsOf(context);
    final shouldAnimate = widget.streakDays > 0 && !disableAnims;
    if (shouldAnimate) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      if (_controller.value != 0.0) {
        _controller.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.streakDays > 0;
    final labelColor = isActive
        ? Colors.white
        : (widget.isDark
            ? const Color(0xFFB3B3C2)
            : const Color(0xFF6C6B70));

    return RepaintBoundary(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRect(
              clipBehavior: Clip.hardEdge,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (_, _) => CustomPaint(
                  size: Size(widget.width, widget.height),
                  painter: _RichAnimatedFlamePainter(
                    phase: _controller.value * 2 * math.pi,
                    isActive: isActive,
                    isDark: widget.isDark,
                  ),
                ),
              ),
            ),
            if (widget.showLabel)
              // Strictly stationary bold streak label with subtle warm shadow
              Padding(
                padding: EdgeInsets.only(top: widget.height * 0.24),
                child: Text(
                  '${widget.streakDays}d',
                  maxLines: 1,
                  style: TextStyle(
                    color: labelColor,
                    fontSize: widget.textSize,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    decoration: TextDecoration.none,
                    shadows: isActive
                        ? const [
                            Shadow(
                              color: Color(0x664A0E18),
                              blurRadius: 8,
                              offset: Offset(0, 1.5),
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RichAnimatedFlamePainter extends CustomPainter {
  const _RichAnimatedFlamePainter({
    required this.phase,
    required this.isActive,
    required this.isDark,
  });

  final double phase;
  final bool isActive;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (!isActive) {
      final calm = Path()
        ..moveTo(w * 0.50, h * 0.14)
        ..cubicTo(w * 0.64, h * 0.30, w * 0.86, h * 0.43, w * 0.86, h * 0.66)
        ..cubicTo(w * 0.86, h * 0.86, w * 0.70, h * 0.96, w * 0.50, h * 0.96)
        ..cubicTo(w * 0.30, h * 0.96, w * 0.14, h * 0.86, w * 0.14, h * 0.66)
        ..cubicTo(w * 0.14, h * 0.49, w * 0.26, h * 0.39, w * 0.33, h * 0.33)
        ..cubicTo(w * 0.34, h * 0.41, w * 0.37, h * 0.45, w * 0.40, h * 0.44)
        ..cubicTo(w * 0.39, h * 0.31, w * 0.45, h * 0.21, w * 0.50, h * 0.14)
        ..close();
      canvas.drawPath(
        calm,
        Paint()
          ..color =
              isDark ? const Color(0xFF282834) : const Color(0xFFE4E2DC),
      );
      canvas.drawPath(
        calm,
        Paint()
          ..color =
              isDark ? const Color(0x30FFFFFF) : const Color(0x28141416)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );
      return;
    }

    // Smooth dual-frequency oscillations for lively calm motion
    final mainSwayX =
        (math.sin(phase) * 0.055 + math.sin(phase * 2.0 + 0.6) * 0.025) * w;
    final mainStretchY =
        (math.sin(phase * 2.0) * 0.042 + math.cos(phase * 3.0) * 0.015) * h;
    final leftFlickerY = math.sin(phase * 2.0 + 1.4) * 0.045 * h;
    final leftFlickerX = math.cos(phase * 2.0 + 0.5) * 0.028 * w;
    final rightFlickerY = math.cos(phase * 2.0 + 0.9) * 0.042 * h;
    final rightFlickerX = math.sin(phase * 2.0 + 1.8) * 0.026 * w;

    // 0. Strong layered breathing ambient aura (0.22 -> 0.38 alpha)
    final auraAlpha = 0.30 + 0.08 * math.sin(phase);
    final auraCenter = Offset(w * 0.50, h * 0.60);
    canvas.drawCircle(
      auraCenter,
      w * 0.52,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFF6B35).withValues(alpha: auraAlpha),
            const Color(0xFFFF3B5C).withValues(alpha: auraAlpha * 0.50),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: auraCenter, radius: w * 0.52)),
    );

    // 1. Outer dynamic flame body with 2 visible side flicker tongues
    final tipX = w * 0.50 + mainSwayX;
    final tipY = (h * 0.09 + mainStretchY).clamp(h * 0.04, h * 0.17);
    final outerPath = Path()
      ..moveTo(tipX, tipY)
      // Right curve -> right side tongue
      ..cubicTo(
        w * 0.60 + mainSwayX * 0.4,
        h * 0.25,
        w * 0.68,
        h * 0.33,
        w * 0.72,
        h * 0.44,
      )
      ..cubicTo(
        w * 0.77 + rightFlickerX,
        h * 0.37 + rightFlickerY,
        w * 0.84 + rightFlickerX,
        h * 0.35 + rightFlickerY,
        w * 0.86,
        h * 0.46 + rightFlickerY * 0.5,
      )
      ..cubicTo(w * 0.90, h * 0.62, w * 0.86, h * 0.78, w * 0.74, h * 0.89)
      ..cubicTo(w * 0.66, h * 0.96, w * 0.58, h * 0.97, w * 0.50, h * 0.97)
      // Left bowl -> left side tongue
      ..cubicTo(w * 0.42, h * 0.97, w * 0.34, h * 0.96, w * 0.26, h * 0.89)
      ..cubicTo(w * 0.14, h * 0.78, w * 0.10, h * 0.60, w * 0.15, h * 0.44)
      ..cubicTo(
        w * 0.18 + leftFlickerX,
        h * 0.32 + leftFlickerY,
        w * 0.26 + leftFlickerX,
        h * 0.30 + leftFlickerY,
        w * 0.31,
        h * 0.43,
      )
      ..cubicTo(
        w * 0.35,
        h * 0.31,
        w * 0.42 + mainSwayX * 0.4,
        h * 0.21,
        tipX,
        tipY,
      )
      ..close();

    canvas.drawPath(
      outerPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFFFF3B5C), Color(0xFFFF6B35), Color(0xFFFF9F43)],
          stops: [0.0, 0.52, 1.0],
        ).createShader(Offset.zero & size),
    );

    // 2. Middle luminous flame tongue (slightly out of phase)
    final midSwayX =
        (math.sin(phase + 1.05) * 0.042 + math.sin(phase * 3.0) * 0.018) * w;
    final midTipY = (h * 0.28 + math.sin(phase * 2.0 + 0.8) * 0.036 * h)
        .clamp(h * 0.22, h * 0.36);
    final midPath = Path()
      ..moveTo(w * 0.50 + midSwayX, midTipY)
      ..cubicTo(w * 0.63, h * 0.44, w * 0.76, h * 0.56, w * 0.74, h * 0.74)
      ..cubicTo(w * 0.72, h * 0.89, w * 0.62, h * 0.94, w * 0.50, h * 0.94)
      ..cubicTo(w * 0.38, h * 0.94, w * 0.28, h * 0.89, w * 0.26, h * 0.74)
      ..cubicTo(w * 0.24, h * 0.56, w * 0.37, h * 0.44, w * 0.50 + midSwayX,
          midTipY)
      ..close();
    canvas.drawPath(
      midPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            const Color(0xFFFF7A3D).withValues(alpha: 0.78),
            const Color(0xFFFFC048).withValues(alpha: 0.62),
          ],
        ).createShader(Offset.zero & size),
    );

    // 3. Bright warm inner core tear near lower center
    final corePulse = 1.0 + 0.07 * math.sin(phase * 2.0 + 1.6);
    final coreTipY = h * (0.56 - 0.05 * corePulse);
    final corePath = Path()
      ..moveTo(w * 0.50 + midSwayX * 0.35, coreTipY)
      ..cubicTo(w * 0.60, h * 0.64, w * 0.64, h * 0.76, w * 0.61, h * 0.86)
      ..cubicTo(w * 0.58, h * 0.92, w * 0.54, h * 0.93, w * 0.50, h * 0.93)
      ..cubicTo(w * 0.46, h * 0.93, w * 0.42, h * 0.92, w * 0.39, h * 0.86)
      ..cubicTo(w * 0.36, h * 0.76, w * 0.40, h * 0.64,
          w * 0.50 + midSwayX * 0.35, coreTipY)
      ..close();
    canvas.drawPath(
      corePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            const Color(0xFFFFF3C4).withValues(alpha: 0.48),
            const Color(0xFFFFE082).withValues(alpha: 0.32),
          ],
        ).createShader(Offset.zero & size),
    );

    // 4. 7 crisp rising glowing ember sparks clipped safely inside bounds
    final embers = const [
      (offset: 0.00, baseX: 0.46, radius: 1.9, amp: 0.075),
      (offset: 0.14, baseX: 0.56, radius: 1.4, amp: -0.065),
      (offset: 0.29, baseX: 0.38, radius: 1.6, amp: 0.070),
      (offset: 0.44, baseX: 0.62, radius: 1.3, amp: -0.060),
      (offset: 0.58, baseX: 0.50, radius: 1.8, amp: 0.055),
      (offset: 0.73, baseX: 0.42, radius: 1.2, amp: -0.070),
      (offset: 0.87, baseX: 0.58, radius: 1.5, amp: 0.065),
    ];
    final norm = (phase / (2 * math.pi)) % 1.0;
    for (final e in embers) {
      final t = (norm + e.offset) % 1.0;
      final y = h * (0.29 - t * 0.26);
      final x = w * (e.baseX + math.sin(t * math.pi * 2.2) * e.amp);
      final alpha = math.sin(t * math.pi).clamp(0.0, 1.0) * 0.82;
      if (alpha > 0.04) {
        canvas.drawCircle(
          Offset(x, y),
          e.radius,
          Paint()..color = const Color(0xFFFFD07A).withValues(alpha: alpha),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RichAnimatedFlamePainter old) =>
      old.phase != phase ||
      old.isActive != isActive ||
      old.isDark != isDark;
}
