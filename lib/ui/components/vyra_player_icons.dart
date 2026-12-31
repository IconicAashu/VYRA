import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// Unified soft, plump, rounded player transport icon family shared identically
/// between `ClassicPlayerScreen` and `ImmersivePlayerScreen` (`StrokeCap.round`,
/// `StrokeJoin.round`, matched optical stroke weight).

/// 1. Rounded Queue + eighth-note icon (`23×23`): 3 smooth rounded horizontal
///    pill-lines paired with a plump curved eighth note (`♪`) tucked bottom-right.
class VyraRoundedQueueIcon extends StatelessWidget {
  const VyraRoundedQueueIcon({
    super.key,
    required this.color,
    this.size = 23,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RoundedQueuePainter(color: color),
        ),
      ),
    );
  }
}

class _RoundedQueuePainter extends CustomPainter {
  const _RoundedQueuePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 3 smoothly rounded horizontal pill-lines (bottom shortened for the note).
    canvas.drawLine(const Offset(3.4, 6.3), const Offset(19.6, 6.3), stroke);
    canvas.drawLine(const Offset(3.4, 11.8), const Offset(13.8, 11.8), stroke);
    canvas.drawLine(const Offset(3.4, 17.3), const Offset(10.6, 17.3), stroke);

    // Cute plump rounded eighth-note tucked cleanly bottom-right.
    final stem = Path()
      ..moveTo(17.9, 17.8)
      ..lineTo(17.9, 11.1)
      ..quadraticBezierTo(17.9, 10.6, 18.4, 10.8)
      ..quadraticBezierTo(20.6, 11.6, 21.1, 13.4);
    canvas.drawPath(stem, stroke);

    canvas.save();
    canvas.translate(15.65, 18.25);
    canvas.rotate(-0.32);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 5.2, height: 4.1),
      fill,
    );
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RoundedQueuePainter old) => old.color != color;
}

/// 2. Rounded Shuffle icon (`22×22`): smoothly curved crossing cubic-Bezier
///    S-ribbon paths with compact softly rounded chevron arrowheads.
class VyraRoundedShuffleIcon extends StatelessWidget {
  const VyraRoundedShuffleIcon({
    super.key,
    required this.color,
    this.size = 22,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RoundedShufflePainter(color: color),
        ),
      ),
    );
  }
}

class _RoundedShufflePainter extends CustomPainter {
  const _RoundedShufflePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final topToBottom = Path()
      ..moveTo(3.4, 7.2)
      ..lineTo(6.2, 7.2)
      ..cubicTo(10.6, 7.2, 13.2, 16.8, 17.6, 16.8)
      ..lineTo(20.0, 16.8);
    canvas.drawPath(topToBottom, stroke);

    final bottomToTop = Path()
      ..moveTo(3.4, 16.8)
      ..lineTo(6.2, 16.8)
      ..cubicTo(10.6, 16.8, 13.2, 7.2, 17.6, 7.2)
      ..lineTo(20.0, 7.2);
    canvas.drawPath(bottomToTop, stroke);

    final arrowTop = Path()
      ..moveTo(17.7, 4.75)
      ..lineTo(20.3, 7.2)
      ..lineTo(17.7, 9.65);
    canvas.drawPath(arrowTop, stroke);

    final arrowBottom = Path()
      ..moveTo(17.7, 14.35)
      ..lineTo(20.3, 16.8)
      ..lineTo(17.7, 19.25);
    canvas.drawPath(arrowBottom, stroke);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RoundedShufflePainter old) =>
      old.color != color;
}

/// 3. Rounded Repeat icon (`22×22`): smoothly pill-rounded loop with soft
///    rounded arrowheads and optional centered `"1"` badge when [isOne] is true.
class VyraRoundedRepeatIcon extends StatelessWidget {
  const VyraRoundedRepeatIcon({
    super.key,
    required this.color,
    this.isOne = false,
    this.size = 22,
  });

  final Color color;
  final bool isOne;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RoundedRepeatPainter(color: color, isOne: isOne),
        ),
      ),
    );
  }
}

class _RoundedRepeatPainter extends CustomPainter {
  const _RoundedRepeatPainter({
    required this.color,
    required this.isOne,
  });

  final Color color;
  final bool isOne;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final topArc = Path()
      ..moveTo(3.8, 11.4)
      ..quadraticBezierTo(3.8, 6.9, 8.6, 6.9)
      ..lineTo(19.2, 6.9);
    canvas.drawPath(topArc, stroke);

    final topArrow = Path()
      ..moveTo(16.7, 4.45)
      ..lineTo(19.45, 6.9)
      ..lineTo(16.7, 9.35);
    canvas.drawPath(topArrow, stroke);

    final bottomArc = Path()
      ..moveTo(20.2, 12.6)
      ..quadraticBezierTo(20.2, 17.1, 15.4, 17.1)
      ..lineTo(4.8, 17.1);
    canvas.drawPath(bottomArc, stroke);

    final bottomArrow = Path()
      ..moveTo(7.3, 14.65)
      ..lineTo(4.55, 17.1)
      ..lineTo(7.3, 19.55);
    canvas.drawPath(bottomArrow, stroke);

    if (isOne) {
      final onePath = Path()
        ..moveTo(10.8, 10.65)
        ..lineTo(12.25, 9.7)
        ..lineTo(12.25, 14.4);
      canvas.drawPath(
        onePath,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.95
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RoundedRepeatPainter old) =>
      old.color != color || old.isOne != isOne;
}

/// 4. Shared thin 3-horizontal-slider Equalizer icon (`21×21`).
class VyraEqualizerIcon extends StatelessWidget {
  const VyraEqualizerIcon({
    super.key,
    required this.color,
    this.size = 21,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _EqualizerSlidersPainter(color: color),
        ),
      ),
    );
  }
}

class _EqualizerSlidersPainter extends CustomPainter {
  const _EqualizerSlidersPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
    final knobPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    const ys = [0.24, 0.50, 0.76];
    const knobs = [0.36, 0.70, 0.44];
    for (var i = 0; i < 3; i++) {
      final y = h * ys[i];
      canvas.drawLine(Offset(w * 0.14, y), Offset(w * 0.86, y), linePaint);
      canvas.drawCircle(Offset(w * knobs[i], y), 2.25, knobPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EqualizerSlidersPainter old) =>
      old.color != color;
}

/// 5. Shared rounded Lyrics chat-bubble icon (`22×22`) with clean balanced
///    horizontal lines inside (consistent stroke weight — never drops a line!).
class VyraLyricsIcon extends StatelessWidget {
  const VyraLyricsIcon({
    super.key,
    required this.color,
    this.filled = false,
    this.size = 22,
  });

  final Color color;
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _LyricsBubblePainter(color: color, filled: filled),
        ),
      ),
    );
  }
}

class _LyricsBubblePainter extends CustomPainter {
  const _LyricsBubblePainter({required this.color, this.filled = false});

  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bubble = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.10, h * 0.12, w * 0.80, h * 0.62),
      Radius.circular(w * 0.22),
    );
    final path = Path()
      ..addRRect(bubble)
      ..moveTo(w * 0.26, h * 0.72)
      ..lineTo(w * 0.20, h * 0.90)
      ..lineTo(w * 0.44, h * 0.74);

    if (filled) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.24)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.75
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawLine(
      Offset(w * 0.29, h * 0.35),
      Offset(w * 0.71, h * 0.35),
      linePaint,
    );
    canvas.drawLine(
      Offset(w * 0.29, h * 0.53),
      Offset(w * 0.57, h * 0.53),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _LyricsBubblePainter old) =>
      old.color != color || old.filled != filled;
}

/// 6. Shared rounded Heart button with coral `#FF3B5C` spring pop + 360ms
///    radial glow ring & 8-dot sparkle burst!
class VyraHeartButton extends StatefulWidget {
  const VyraHeartButton({
    super.key,
    required this.isFavorite,
    required this.onToggle,
    this.size = 23,
    this.activeColor,
    this.inactiveColor,
    this.buttonSize = 48,
  });

  final bool isFavorite;
  final VoidCallback onToggle;
  final double size;
  final Color? activeColor;
  final Color? inactiveColor;
  final double buttonSize;

  @override
  State<VyraHeartButton> createState() => _VyraHeartButtonState();
}

class _VyraHeartButtonState extends State<VyraHeartButton>
    with TickerProviderStateMixin {
  late final AnimationController _burstController;
  late final AnimationController _scaleController;

  @override
  void initState() {
    super.initState();
    _burstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _scaleController = AnimationController.unbounded(
      vsync: this,
      value: 1.0,
    );
  }

  void _triggerTap() {
    final nowLiked = !widget.isFavorite;
    _scaleController.value = 1.30;
    _scaleController.animateWith(
      SpringSimulation(
        SpringDescription.withDampingRatio(
          mass: 1.0,
          stiffness: 460.0,
          ratio: 0.45,
        ),
        1.30,
        1.0,
        0.0,
      ),
    );
    if (nowLiked) {
      _burstController.forward(from: 0.0);
    }
    widget.onToggle();
  }

  @override
  void dispose() {
    _burstController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inactive = widget.inactiveColor ?? Colors.white.withValues(alpha: 0.90);
    return SizedBox(
      width: widget.buttonSize,
      height: widget.buttonSize,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _burstController,
              builder: (_, _) {
                final bt = _burstController.value;
                if (bt <= 0.0 || bt >= 1.0) {
                  return const SizedBox.shrink();
                }
                return SizedBox(
                  width: widget.buttonSize + 16,
                  height: widget.buttonSize + 16,
                  child: CustomPaint(
                    painter: _HeartBurstPainter(progress: bt),
                  ),
                );
              },
            ),
          ),
          AnimatedBuilder(
            animation: _scaleController,
            builder: (_, child) => Transform.scale(
              scale: _scaleController.value.clamp(0.8, 1.45),
              child: child,
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _triggerTap,
              child: Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      widget.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: widget.isFavorite
                          ? (widget.activeColor ?? const Color(0xFFFF3B5C))
                          : inactive,
                      size: widget.size,
                    ),
                    if (widget.isFavorite && widget.activeColor == null)
                      Icon(
                        Icons.favorite_border_rounded,
                        color: Colors.white,
                        size: widget.size + 0.5,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeartBurstPainter extends CustomPainter {
  const _HeartBurstPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final eased = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final fade = (1.0 - progress).clamp(0.0, 1.0);

    final ringRadius = 10.0 + 18.0 * eased;
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = const Color(0xFFFF3B5C).withValues(alpha: 0.55 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * (1.0 - 0.55 * eased),
    );

    const dotCount = 8;
    for (var i = 0; i < dotCount; i++) {
      final angle = (i * (math.pi * 2 / dotCount)) + (progress * 0.18);
      final dist =
          11.0 + 19.0 * eased + (i.isEven ? 2.5 * eased : -1.0 * eased);
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      final dotRadius = (i.isEven ? 2.2 : 1.5) * (1.0 - 0.65 * progress);
      canvas.drawCircle(
        pos,
        dotRadius,
        Paint()
          ..color = (i.isEven ? const Color(0xFFFF3B5C) : Colors.white)
              .withValues(alpha: 0.92 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeartBurstPainter old) =>
      old.progress != progress;
}
