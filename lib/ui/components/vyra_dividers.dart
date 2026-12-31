import 'package:material_ui/material_ui.dart';

import '../theme/vyra_theme.dart';

/// Lightweight horizontal dashed divider (`CustomPainter`) for crisp editorial
/// separation across open-canvas sections (`height: 1px`, evenly spaced dashes).
class VyraDashedDivider extends StatelessWidget {
  const VyraDashedDivider({
    super.key,
    this.horizontalPadding = 12,
    this.color,
    this.dashWidth = 5.0,
    this.dashGap = 5.0,
    this.strokeWidth = 1.0,
  });

  final double horizontalPadding;
  final Color? color;
  final double dashWidth;
  final double dashGap;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final isDark = VyraTheme.of(context).isDark;
    final lineColor = color ??
        (isDark ? const Color(0x24FFFFFF) : const Color(0x26141416));
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: SizedBox(
        height: strokeWidth,
        width: double.infinity,
        child: CustomPaint(
          painter: _DashedLinePainter(
            color: lineColor,
            dashWidth: dashWidth,
            dashGap: dashGap,
            strokeWidth: strokeWidth,
          ),
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({
    required this.color,
    required this.dashWidth,
    required this.dashGap,
    required this.strokeWidth,
  });

  final Color color;
  final double dashWidth;
  final double dashGap;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    var x = 0.0;
    final step = dashWidth + dashGap;
    while (x < size.width) {
      final endX = (x + dashWidth).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(endX, y), paint);
      x += step;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter old) =>
      old.color != color ||
      old.dashWidth != dashWidth ||
      old.dashGap != dashGap ||
      old.strokeWidth != strokeWidth;
}

/// Subtle inset solid hairline divider (`0.5px`).
class VyraInsetDivider extends StatelessWidget {
  const VyraInsetDivider({
    super.key,
    this.startIndent = 72,
    this.endIndent = 16,
    this.color,
  });

  final double startIndent;
  final double endIndent;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? VyraTheme.of(context).divider;
    return Padding(
      padding: EdgeInsets.only(left: startIndent, right: endIndent),
      child: Container(height: 0.5, color: resolved),
    );
  }
}
