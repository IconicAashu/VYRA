import 'package:material_ui/material_ui.dart';

/// Crisp reusable twin-stem wireless earbuds icon (AirPods/Buds silhouette):
/// two symmetrical rounded ear-heads with subtle acoustic dot cutouts atop
/// clean slim tapered vertical stems — instantly recognizable at 18–24px.
class VyraEarbudsIcon extends StatelessWidget {
  const VyraEarbudsIcon({
    super.key,
    this.size = 20,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _VyraEarbudsPainter(color: color),
        ),
      ),
    );
  }
}

class _VyraEarbudsPainter extends CustomPainter {
  const _VyraEarbudsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Slight layer so acoustic dot cutouts punch cleanly through the ear-head.
    canvas.saveLayer(Offset.zero & size, Paint());

    // Left earbud (head curves inward toward right)
    final lHeadRect = Rect.fromCenter(
      center: Offset(s * 0.28, s * 0.30),
      width: s * 0.30,
      height: s * 0.27,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(lHeadRect, Radius.circular(s * 0.135)),
      fill,
    );
    // Left vertical tapered stem
    final lStem = Path()
      ..moveTo(s * 0.155, s * 0.33)
      ..lineTo(s * 0.275, s * 0.33)
      ..lineTo(s * 0.258, s * 0.80)
      ..quadraticBezierTo(s * 0.218, s * 0.88, s * 0.175, s * 0.80)
      ..close();
    canvas.drawPath(lStem, fill);

    // Right earbud (mirrored, head curves inward toward left)
    final rHeadRect = Rect.fromCenter(
      center: Offset(s * 0.72, s * 0.30),
      width: s * 0.30,
      height: s * 0.27,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rHeadRect, Radius.circular(s * 0.135)),
      fill,
    );
    // Right vertical tapered stem
    final rStem = Path()
      ..moveTo(s * 0.725, s * 0.33)
      ..lineTo(s * 0.845, s * 0.33)
      ..lineTo(s * 0.825, s * 0.80)
      ..quadraticBezierTo(s * 0.782, s * 0.88, s * 0.742, s * 0.80)
      ..close();
    canvas.drawPath(rStem, fill);

    // Clear subtle acoustic grille dots inside each ear-head
    final cutout = Paint()
      ..blendMode = BlendMode.clear
      ..isAntiAlias = true;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.34, s * 0.295),
        width: s * 0.085,
        height: s * 0.068,
      ),
      cutout,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s * 0.66, s * 0.295),
        width: s * 0.085,
        height: s * 0.068,
      ),
      cutout,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VyraEarbudsPainter old) => old.color != color;
}

/// Crisp sleek thin-bezel smartphone glyph with a tiny top speaker pill
/// and minimal bottom home indicator for the "This phone" audio output.
class VyraPhoneIcon extends StatelessWidget {
  const VyraPhoneIcon({
    super.key,
    this.size = 20,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _VyraPhonePainter(color: color),
        ),
      ),
    );
  }
}

class _VyraPhonePainter extends CustomPainter {
  const _VyraPhonePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final strokeW = (s * 0.085).clamp(1.25, 2.2);
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..isAntiAlias = true;

    final bodyRect = Rect.fromCenter(
      center: Offset(s * 0.5, s * 0.5),
      width: s * 0.56,
      height: s * 0.84,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, Radius.circular(s * 0.14)),
      outline,
    );

    final pill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    // Tiny top speaker pill
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(s * 0.5, s * 0.19),
          width: s * 0.18,
          height: strokeW * 0.85,
        ),
        Radius.circular(strokeW),
      ),
      pill,
    );

    // Subtle bottom gesture handle
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(s * 0.5, s * 0.81),
          width: s * 0.22,
          height: strokeW * 0.78,
        ),
        Radius.circular(strokeW),
      ),
      pill,
    );
  }

  @override
  bool shouldRepaint(covariant _VyraPhonePainter old) => old.color != color;
}
