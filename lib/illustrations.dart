import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'theme.dart';

/// Original garment drawing, built from vector paths.
class HoodieIllustration extends StatelessWidget {
  const HoodieIllustration({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Illustration of a stitched hoodie with colourful patches',
    child: CustomPaint(painter: _HoodiePainter(), size: const Size(400, 330)),
  );
}

class _HoodiePainter extends CustomPainter {
  Path shape(List<double> points) {
    final p = Path()..moveTo(points[0], points[1]);
    for (int i = 2; i < points.length; i += 6) {
      p.cubicTo(
        points[i],
        points[i + 1],
        points[i + 2],
        points[i + 3],
        points[i + 4],
        points[i + 5],
      );
    }
    return p..close();
  }

  void draw(
    Canvas c,
    Path p,
    Color fill, {
    Color border = const Color(0xff795b43),
  }) {
    c.drawPath(p, Paint()..color = fill);
    c.drawPath(
      p,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  void seam(Canvas c, Path p, Color color) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1;
    for (final m in p.computeMetrics()) {
      for (double d = 0; d < m.length; d += 6) {
        c.drawPath(m.extractPath(d, math.min(d + 3, m.length)), paint);
      }
    }
  }

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 400, size.height / 330);
    final threadLine =
        Paint()
          ..color = const Color(0xffc9a578)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3;
    c.drawPath(
      Path()
        ..moveTo(15, 245)
        ..cubicTo(42, 274, 58, 283, 80, 274)
        ..cubicTo(106, 260, 91, 245, 77, 254)
        ..cubicTo(55, 276, 124, 300, 159, 283),
      threadLine,
    );
    c.drawPath(
      Path()
        ..moveTo(327, 48)
        ..cubicTo(367, 21, 387, 51, 369, 71)
        ..cubicTo(346, 96, 343, 78, 355, 71),
      threadLine,
    );
    c.drawOval(
      const Rect.fromLTWH(79, 281, 242, 23),
      Paint()..color = const Color(0x247b5835),
    );
    const fabric = Color(0xffdcbb8c),
        light = Color(0xffe8cca1),
        shade = Color(0xffc9a474);
    final body = shape([
      145,
      92,
      130,
      96,
      108,
      104,
      96,
      120,
      81,
      143,
      64,
      205,
      57,
      236,
      56,
      245,
      73,
      252,
      91,
      254,
      101,
      240,
      112,
      210,
      121,
      189,
      120,
      218,
      117,
      260,
      119,
      278,
      148,
      287,
      253,
      287,
      282,
      278,
      285,
      249,
      281,
      212,
      279,
      189,
      292,
      217,
      300,
      244,
      310,
      254,
      323,
      252,
      341,
      245,
      343,
      236,
      332,
      194,
      317,
      139,
      302,
      120,
      290,
      104,
      270,
      96,
      255,
      92,
      221,
      84,
      179,
      84,
      145,
      92,
    ]);
    draw(c, body, fabric);
    final left =
        Path()
          ..moveTo(96, 120)
          ..quadraticBezierTo(124, 132, 121, 189);
    final right =
        Path()
          ..moveTo(302, 120)
          ..quadraticBezierTo(276, 134, 279, 189);
    seam(c, left, const Color(0xff98754e));
    seam(c, right, const Color(0xff98754e));
    final hem = shape([
      119,
      267,
      153,
      275,
      248,
      275,
      283,
      267,
      284,
      273,
      283,
      281,
      281,
      286,
      239,
      295,
      155,
      294,
      121,
      286,
      119,
      279,
      119,
      274,
      119,
      267,
    ]);
    draw(c, hem, shade);
    seam(
      c,
      Path()
        ..moveTo(124, 280)
        ..quadraticBezierTo(200, 292, 277, 280),
      light,
    );
    draw(
      c,
      shape([
        58,
        231,
        70,
        233,
        84,
        240,
        95,
        246,
        94,
        252,
        91,
        258,
        87,
        262,
        73,
        260,
        60,
        254,
        53,
        249,
        53,
        244,
        55,
        236,
        58,
        231,
      ]),
      shade,
    );
    draw(
      c,
      shape([
        305,
        246,
        319,
        239,
        332,
        234,
        342,
        231,
        346,
        239,
        348,
        245,
        347,
        249,
        337,
        255,
        325,
        260,
        313,
        262,
        309,
        257,
        306,
        251,
        305,
        246,
      ]),
      shade,
    );
    final hood = shape([
      145,
      94,
      139,
      68,
      147,
      31,
      166,
      22,
      184,
      12,
      216,
      12,
      234,
      22,
      254,
      34,
      261,
      66,
      255,
      94,
      245,
      111,
      224,
      125,
      200,
      131,
      178,
      123,
      155,
      109,
      145,
      94,
    ]);
    draw(c, hood, light);
    draw(
      c,
      shape([
        157,
        79,
        153,
        58,
        167,
        33,
        183,
        30,
        194,
        27,
        208,
        27,
        219,
        30,
        237,
        35,
        249,
        56,
        243,
        79,
        235,
        96,
        220,
        107,
        200,
        116,
        183,
        109,
        165,
        96,
        157,
        79,
      ]),
      shade,
    );
    seam(
      c,
      Path()
        ..moveTo(151, 82)
        ..cubicTo(159, 102, 177, 115, 197, 122),
      thread,
    );
    seam(
      c,
      Path()
        ..moveTo(249, 82)
        ..cubicTo(241, 103, 224, 115, 203, 122),
      thread,
    );
    final cord =
        Paint()
          ..color = const Color(0xfff7e4bf)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round;
    c.drawPath(
      Path()
        ..moveTo(180, 111)
        ..quadraticBezierTo(175, 136, 181, 157),
      cord,
    );
    c.drawPath(
      Path()
        ..moveTo(220, 111)
        ..quadraticBezierTo(225, 134, 219, 150),
      cord,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(178, 155, 6, 9),
        const Radius.circular(2),
      ),
      Paint()..color = thread,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(216, 148, 6, 9),
        const Radius.circular(2),
      ),
      Paint()..color = thread,
    );
    final pocket = shape([
      156,
      211,
      171,
      209,
      227,
      209,
      244,
      211,
      248,
      224,
      256,
      239,
      262,
      247,
      242,
      253,
      158,
      253,
      138,
      247,
      144,
      237,
      152,
      220,
      156,
      211,
    ]);
    draw(c, pocket, light);
    seam(
      c,
      Path()
        ..moveTo(160, 215)
        ..lineTo(143, 245)
        ..quadraticBezierTo(200, 253, 257, 245)
        ..lineTo(240, 215),
      thread,
    );
    // A stitched flower patch on the chest.
    c.drawCircle(
      const Offset(238, 170),
      20,
      Paint()..color = const Color(0xffa54e2b),
    );
    c.drawCircle(
      const Offset(238, 170),
      17,
      Paint()..color = const Color(0xfff6dfab),
    );
    for (int i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      c.drawCircle(
        Offset(238 + 8 * math.cos(a), 170 + 8 * math.sin(a)),
        4.5,
        Paint()..color = const Color(0xffd36b40),
      );
    }
    c.drawCircle(const Offset(238, 170), 4, Paint()..color = ink);
    // Fine flecks suggest woven cloth.
    final random = math.Random(7);
    c.save();
    c.clipPath(body);
    final fleck =
        Paint()
          ..color = const Color(0x18815a37)
          ..strokeWidth = .7;
    for (int i = 0; i < 650; i++) {
      final x = 55 + random.nextDouble() * 290,
          y = 90 + random.nextDouble() * 200;
      c.drawLine(Offset(x, y), Offset(x + 2, y + 1), fleck);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class FabricSwatch extends CustomPainter {
  final Color color;
  FabricSwatch(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final p =
        Paint()
          ..color = color.withValues(alpha: .17)
          ..strokeWidth = 1;
    for (double x = -size.height; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height, size.height), p);
    }
    for (double y = 0; y < size.height; y += 9) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(FabricSwatch old) => color != old.color;
}
