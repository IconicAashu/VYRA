import 'package:material_ui/material_ui.dart';

import '../theme/vyra_theme.dart';

/// Horizontal dashed hairline divider matching VYRA v4.0.1:
/// 1px stroke, 4px dash, 4px gap, 14% alpha, 16px horizontal margin.
class VyraDashedDivider extends StatelessWidget {
  const VyraDashedDivider({
    super.key,
    this.horizontalPadding = 16,
    this.color,
  });

  final double horizontalPadding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final lineColor = color ?? VyraTheme.of(context).dashedDivider;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: SizedBox(
        height: 1,
        width: double.infinity,
        child: CustomPaint(
          painter: _DashedLinePainter(color: lineColor),
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const dashWidth = 4.5;
    const dashGap = 4.0;
    final y = size.height / 2;
    double x = 0;
    while (x < size.width) {
      final end = (x + dashWidth).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Subtle inset solid hairline divider (0.5px, 8% alpha).
class VyraInsetDivider extends StatelessWidget {
  const VyraInsetDivider({
    super.key,
    this.startIndent = 74,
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
