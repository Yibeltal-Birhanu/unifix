import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The launch emblem and its smaller dashboard variants share the same
/// perspective, bevels and lighting. All dimensions use a 240-unit canvas.
class UniFixMark extends StatelessWidget {
  const UniFixMark({
    super.key,
    required this.size,
    this.phase = 1,
    this.qr = false,
  });
  final double size;
  final double phase;
  final bool qr;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(size),
      painter: _MarkPainter(phase, qr),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.phase, this.qr);
  final double phase;
  final bool qr;

  @override
  void paint(Canvas canvas, Size size) {
    final turn = Curves.easeOutCubic.transform(phase);
    final lift = math.sin(math.pi * phase);
    final scale = size.width / 240;
    canvas.scale(scale);
    canvas.translate(120, 122 - 8 * lift);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, 96 + 8 * lift),
        width: 132 - 26 * lift,
        height: 16,
      ),
      Paint()
        ..color = const Color(0x66031829)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    final view = Matrix4.identity()
      ..setEntry(3, 2, -0.0019)
      ..rotateZ((qr ? 0.12 : -0.11) - (1 - turn) * 0.24)
      ..rotateX(-0.26 - lift * 0.12)
      ..rotateY(0.34 - 1.42 * (1 - turn));
    canvas.transform(view.storage);

    // Project each section at its own depth, from the back rim to the face.
    void layer(Path path, double z, Paint paint) {
      canvas.save();
      canvas.transform(Matrix4.translationValues(0, 0, z).storage);
      canvas.drawPath(path, paint);
      canvas.restore();
    }

    void solid(
      Path shape,
      double back,
      double front,
      List<Color> edge,
      List<Color> face,
    ) {
      final side = Paint()
        ..shader = LinearGradient(colors: edge).createShader(shape.getBounds());
      for (double z = back; z < front; z += 1) {
        layer(shape, z, side);
      }
      layer(
        shape,
        front,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: face,
          ).createShader(shape.getBounds()),
      );
      layer(
        shape,
        front,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0x8FFFFFFF),
      );
    }

    final tile = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-79, -79, 158, 158),
          const Radius.circular(40),
        ),
      );
    solid(
      tile,
      -24,
      0,
      const [
        Color(0xFF1B98AC),
        Color(0xFF064275),
        Color(0xFF052C51),
        Color(0xFF097B89),
      ],
      qr
          ? const [Color(0xFFFFFFFF), Color(0xFFC8F6F0)]
          : const [
              Color(0xFF5ACBFF),
              Color(0xFF126ED4),
              Color(0xFF008F95),
              Color(0xFF3EE7BD),
            ],
    );
    if (qr) {
      _qr(canvas);
      return;
    }

    final tool = Path()
      ..moveTo(-12, -40)
      ..cubicTo(-14, -53, -27, -61, -40, -57)
      ..lineTo(-26, -43)
      ..lineTo(-30, -30)
      ..lineTo(-43, -26)
      ..lineTo(-57, -40)
      ..cubicTo(-61, -20, -45, -9, -30, -12)
      ..lineTo(24, 44)
      ..cubicTo(37, 59, 59, 37, 44, 24)
      ..lineTo(-12, -30)
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(34, 34), radius: 5.5))
      ..fillType = PathFillType.evenOdd;
    solid(
      tool,
      1,
      12,
      const [Color(0xFF6796B0), Color(0xFF14588D), Color(0xFF8AD1E2)],
      const [Colors.white, Color(0xFFE1F3FF), Colors.white],
    );
    final z =
        14 +
        (1 -
                Curves.easeOutBack.transform(
                  ((phase - 0.32) / 0.68).clamp(0, 1),
                )) *
            30;
    final center = Offset(47, -45 - (z - 14) * 0.65);
    final coin = Path()..addOval(Rect.fromCircle(center: center, radius: 29));
    solid(
      coin,
      z - 10,
      z,
      const [Color(0xFF00AD97), Color(0xFF025665), Color(0xFF00C2AA)],
      const [Color(0xFFD1FFF6), Color(0xFF75FFD1), Color(0xFF41DCC0)],
    );
    final tick = Path()
      ..moveTo(-12, 0)
      ..lineTo(-4, 8)
      ..lineTo(13, -10);
    layer(
      tick.shift(center),
      z + 1,
      Paint()
        ..color = const Color(0xFF04566A)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  void _qr(Canvas canvas) {
    final ink = Paint()..color = const Color(0xFF063554);
    for (final p in const [Offset(-53, -53), Offset(9, -53), Offset(-53, 9)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          p & const Size.square(44),
          const Radius.circular(8),
        ),
        ink,
      );
      canvas.drawRect(
        (p + const Offset(8, 8)) & const Size.square(28),
        Paint()..color = Colors.white,
      );
      canvas.drawRect((p + const Offset(15, 15)) & const Size.square(14), ink);
    }
    for (final r in const [
      Rect.fromLTWH(9, 9, 14, 28),
      Rect.fromLTWH(23, 23, 14, 14),
      Rect.fromLTWH(39, 9, 14, 14),
      Rect.fromLTWH(35, 37, 18, 16),
      Rect.fromLTWH(9, 43, 14, 10),
    ]) {
      canvas.drawRect(r, ink);
    }
    for (final blur in [8.0, 0.0]) {
      final laser = Paint()
        ..color = const Color(0xFF00E9A9)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = blur + 5;
      if (blur > 0) laser.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      canvas.drawLine(const Offset(-90, 0), const Offset(90, 0), laser);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      phase != oldDelegate.phase || qr != oldDelegate.qr;
}
