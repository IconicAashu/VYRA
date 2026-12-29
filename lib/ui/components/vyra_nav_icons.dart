import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Unified custom rounded 24×24 navigation icon family for VYRA's 4-tab dock.
///
/// Every icon shares identical optical size, generous organic corner rounding,
/// and balanced visual weight across two refined states:
/// - `isActive == true`: plush solid filled glyph with crisp inner negative-space cutouts.
/// - `isActive == false`: clean soft-rounded `1.9px` stroke with rounded caps & joins.
class VyraNavIcon extends StatelessWidget {
  const VyraNavIcon({
    super.key,
    required this.tabIndex,
    required this.isActive,
    required this.color,
    this.size = 24,
  });

  final int tabIndex;
  final bool isActive;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return switch (tabIndex) {
      0 => VyraHomeNavIcon(isActive: isActive, color: color, size: size),
      1 => VyraSongsNavIcon(isActive: isActive, color: color, size: size),
      2 => VyraLibraryNavIcon(isActive: isActive, color: color, size: size),
      _ => VyraSearchNavIcon(isActive: isActive, color: color, size: size),
    };
  }
}

/// 1. Home: Softly curved arched/rounded roof house with plush rounded body corners
///    and a centered bottom pill-door cutout when filled.
class VyraHomeNavIcon extends StatelessWidget {
  const VyraHomeNavIcon({
    super.key,
    required this.isActive,
    required this.color,
    this.size = 24,
  });

  final bool isActive;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _HomeNavIconPainter(isActive: isActive, color: color),
        ),
      ),
    );
  }
}

class _HomeNavIconPainter extends CustomPainter {
  const _HomeNavIconPainter({required this.isActive, required this.color});

  final bool isActive;
  final Color color;

  Path _buildHouseOutline() {
    // Organic gently-arched roof + rounded walls & floor (normalized on 24x24).
    return Path()
      ..moveTo(10.15, 3.15)
      ..quadraticBezierTo(12.0, 1.85, 13.85, 3.15)
      ..lineTo(20.15, 7.95)
      ..quadraticBezierTo(21.4, 8.95, 21.4, 10.6)
      ..lineTo(21.4, 16.9)
      ..quadraticBezierTo(21.4, 21.1, 17.2, 21.1)
      ..lineTo(6.8, 21.1)
      ..quadraticBezierTo(2.6, 21.1, 2.6, 16.9)
      ..lineTo(2.6, 10.6)
      ..quadraticBezierTo(2.6, 8.95, 3.85, 7.95)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final house = _buildHouseOutline();

    if (isActive) {
      // Plush filled house with centered rounded pill-door cutout via evenOdd.
      final door = Path()
        ..addRRect(
          RRect.fromRectAndCorners(
            const Rect.fromLTWH(9.6, 13.6, 4.8, 7.7),
            topLeft: const Radius.circular(2.4),
            topRight: const Radius.circular(2.4),
          ),
        );
      final combined = Path.combine(PathOperation.difference, house, door);
      canvas.drawPath(
        combined,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
    } else {
      final stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      canvas.drawPath(house, stroke);
      // Subtle centered rounded doorway arch in inactive state for warmth & cohesion.
      final arch = Path()
        ..moveTo(9.8, 20.9)
        ..lineTo(9.8, 16.0)
        ..quadraticBezierTo(9.8, 13.8, 12.0, 13.8)
        ..quadraticBezierTo(14.2, 13.8, 14.2, 16.0)
        ..lineTo(14.2, 20.9);
      canvas.drawPath(arch, stroke);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HomeNavIconPainter old) =>
      old.isActive != isActive || old.color != color;
}

/// 2. Songs: Modern plump rounded double-beam eighth note (♫) with smooth
///    tilted rounded noteheads and softly arched top beam.
class VyraSongsNavIcon extends StatelessWidget {
  const VyraSongsNavIcon({
    super.key,
    required this.isActive,
    required this.color,
    this.size = 24,
  });

  final bool isActive;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _SongsNavIconPainter(isActive: isActive, color: color),
        ),
      ),
    );
  }
}

class _SongsNavIconPainter extends CustomPainter {
  const _SongsNavIconPainter({required this.isActive, required this.color});

  final bool isActive;
  final Color color;

  void _drawTiltedOval(
    Canvas canvas,
    Offset center,
    double rx,
    double ry,
    double angleRad,
    Paint paint,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angleRad);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      paint,
    );
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    if (isActive) {
      final fill = Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      final stemPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.15
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;

      // Stems going up into a softly arched thick rounded beam.
      canvas.drawLine(const Offset(8.5, 16.5), const Offset(8.5, 6.2), stemPaint);
      canvas.drawLine(
        const Offset(19.5, 14.5),
        const Offset(19.5, 4.4),
        stemPaint,
      );

      // Softly arched plush top beam.
      final beam = Path()
        ..moveTo(7.45, 5.55)
        ..quadraticBezierTo(13.6, 3.05, 18.95, 2.85)
        ..quadraticBezierTo(20.55, 2.8, 20.55, 4.45)
        ..lineTo(20.55, 6.7)
        ..quadraticBezierTo(13.7, 6.95, 7.45, 9.25)
        ..close();
      canvas.drawPath(beam, fill);

      // Smooth tilted plush noteheads.
      _drawTiltedOval(canvas, const Offset(6.1, 17.3), 3.35, 2.7, -0.32, fill);
      _drawTiltedOval(
        canvas,
        const Offset(17.1, 15.35),
        3.35,
        2.7,
        -0.32,
        fill,
      );
    } else {
      final stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;

      // Softly arched single top beam + gentle secondary hint curve.
      final stemsAndBeam = Path()
        ..moveTo(8.9, 16.6)
        ..lineTo(8.9, 7.0)
        ..quadraticBezierTo(8.9, 5.55, 10.35, 5.15)
        ..quadraticBezierTo(14.5, 4.0, 18.0, 3.55)
        ..quadraticBezierTo(19.6, 3.35, 19.6, 4.95)
        ..lineTo(19.6, 14.6);
      canvas.drawPath(stemsAndBeam, stroke);

      // Subtle second arched beam line for double-beam clarity.
      final secondBeam = Path()
        ..moveTo(8.9, 9.25)
        ..quadraticBezierTo(14.2, 7.8, 19.6, 7.25);
      canvas.drawPath(secondBeam, stroke);

      // Tilted hollow rounded noteheads.
      _drawTiltedOval(
        canvas,
        const Offset(6.2, 17.3),
        3.0,
        2.35,
        -0.32,
        stroke,
      );
      _drawTiltedOval(
        canvas,
        const Offset(16.9, 15.35),
        3.0,
        2.35,
        -0.32,
        stroke,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SongsNavIconPainter old) =>
      old.isActive != isActive || old.color != color;
}

/// 3. Library: Modern, minimal rounded layered music-collection stack —
///    a plush rounded front album card with a soft play cutout/glyph and two
///    subtly stepped curved back-sleeves peeking cleanly behind its top edge.
class VyraLibraryNavIcon extends StatelessWidget {
  const VyraLibraryNavIcon({
    super.key,
    required this.isActive,
    required this.color,
    this.size = 24,
  });

  final bool isActive;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _LibraryNavIconPainter(isActive: isActive, color: color),
        ),
      ),
    );
  }
}

class _LibraryNavIconPainter extends CustomPainter {
  const _LibraryNavIconPainter({required this.isActive, required this.color});

  final bool isActive;
  final Color color;

  Path _roundedPlayTriangle(Offset center, double r) {
    // Smooth gently rounded play triangle pointing right.
    final p0 = Offset(center.dx - r * 0.62, center.dy - r * 0.82);
    final p1 = Offset(center.dx + r * 0.92, center.dy);
    final p2 = Offset(center.dx - r * 0.62, center.dy + r * 0.82);
    return Path()
      ..moveTo(p0.dx, p0.dy + 0.55)
      ..quadraticBezierTo(p0.dx, p0.dy - 0.15, p0.dx + 0.65, p0.dy + 0.18)
      ..lineTo(p1.dx - 0.55, p1.dy - 0.30)
      ..quadraticBezierTo(p1.dx + 0.15, p1.dy, p1.dx - 0.55, p1.dy + 0.30)
      ..lineTo(p2.dx + 0.65, p2.dy - 0.18)
      ..quadraticBezierTo(p2.dx, p2.dy + 0.15, p2.dx, p2.dy - 0.55)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final frontRect = RRect.fromRectAndRadius(
      const Rect.fromLTRB(3.0, 9.0, 21.0, 21.1),
      const Radius.circular(4.2),
    );

    if (isActive) {
      final fill = Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      // Two subtly stepped curved back-sleeves peeking behind the top edge.
      final backSleeve = Path()
        ..moveTo(7.4, 3.85)
        ..quadraticBezierTo(7.4, 2.55, 8.9, 2.55)
        ..lineTo(15.1, 2.55)
        ..quadraticBezierTo(16.6, 2.55, 16.6, 3.85)
        ..lineTo(16.6, 4.15)
        ..lineTo(7.4, 4.15)
        ..close();
      canvas.drawPath(
        backSleeve,
        Paint()
          ..color = color.withValues(alpha: 0.42)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      final midSleeve = Path()
        ..moveTo(5.1, 6.75)
        ..quadraticBezierTo(5.1, 5.25, 6.8, 5.25)
        ..lineTo(17.2, 5.25)
        ..quadraticBezierTo(18.9, 5.25, 18.9, 6.75)
        ..lineTo(18.9, 7.55)
        ..lineTo(5.1, 7.55)
        ..close();
      canvas.drawPath(
        midSleeve,
        Paint()
          ..color = color.withValues(alpha: 0.72)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );

      // Plush front rounded album card with clean negative-space rounded play cutout.
      final frontPath = Path()..addRRect(frontRect);
      final playCut = _roundedPlayTriangle(const Offset(12.2, 15.05), 3.15);
      final combined = Path.combine(PathOperation.difference, frontPath, playCut);
      canvas.drawPath(combined, fill);
    } else {
      final stroke = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;

      // Top-most peeking sleeve arc.
      final backArc = Path()
        ..moveTo(8.2, 3.25)
        ..lineTo(15.8, 3.25);
      canvas.drawPath(backArc, stroke);

      // Middle peeking sleeve arc.
      final midArc = Path()
        ..moveTo(5.8, 6.15)
        ..lineTo(18.2, 6.15);
      canvas.drawPath(midArc, stroke);

      // Rounded front album card outline.
      canvas.drawRRect(frontRect, stroke);

      // Minimal soft rounded play triangle centered inside.
      final play = _roundedPlayTriangle(const Offset(12.25, 15.05), 2.55);
      canvas.drawPath(
        play,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.75
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LibraryNavIconPainter old) =>
      old.isActive != isActive || old.color != color;
}

/// 4. Search: Plump, balanced rounded magnifying glass matching the exact visual
///    weight of the other 3 custom icons (`strokeWidth: 2.3` active / `1.9` inactive).
class VyraSearchNavIcon extends StatelessWidget {
  const VyraSearchNavIcon({
    super.key,
    required this.isActive,
    required this.color,
    this.size = 24,
  });

  final bool isActive;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _SearchNavIconPainter(isActive: isActive, color: color),
        ),
      ),
    );
  }
}

class _SearchNavIconPainter extends CustomPainter {
  const _SearchNavIconPainter({required this.isActive, required this.color});

  final bool isActive;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    const center = Offset(10.65, 10.65);
    const radius = 6.95;
    final sw = isActive ? 2.35 : 1.9;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    if (isActive) {
      // Soft plush glass interior tint so the active Search lens matches filled weight.
      canvas.drawCircle(
        center,
        radius - sw * 0.35,
        Paint()
          ..color = color.withValues(alpha: 0.14)
          ..style = PaintingStyle.fill
          ..isAntiAlias = true,
      );
    }

    canvas.drawCircle(center, radius, paint);

    // Smooth rounded-cap diagonal handle at 45°.
    final diag = math.sqrt1_2;
    final start = Offset(
      center.dx + (radius + (isActive ? 0.55 : 0.75)) * diag,
      center.dy + (radius + (isActive ? 0.55 : 0.75)) * diag,
    );
    const end = Offset(20.6, 20.6);
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 2.65 : 2.05
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SearchNavIconPainter old) =>
      old.isActive != isActive || old.color != color;
}
