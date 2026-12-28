import 'dart:math' as math;
import 'package:flutter/material.dart';

const ink = Color(0xff302822);
const muted = Color(0xff6b5d52);
const paper = Color(0xfff7f1e5);
const surface = Color(0xfffffbf3);
const thread = Color(0xffa54e2b);

Color hexColor(String value) =>
    Color(0xff000000 | int.parse(value.replaceFirst('#', ''), radix: 16));

class ThreadsTheme {
  static ThemeData get data => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: paper,
    colorScheme: ColorScheme.fromSeed(seedColor: thread, surface: surface),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: ink, fontSize: 17, height: 1.5),
      bodyMedium: TextStyle(color: ink, fontSize: 15, height: 1.45),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xffd8cbb8)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xffd8cbb8)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: thread, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ink,
        foregroundColor: surface,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        side: const BorderSide(color: Color(0xffcdbda8)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

TextStyle display(double size) => TextStyle(
  fontFamily: 'Fraunces',
  fontSize: size,
  fontWeight: FontWeight.w700,
  color: ink,
  height: 1.08,
  letterSpacing: -size * .045,
);

BoxDecoration panel({Color color = surface, double radius = 24}) =>
    BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: const Color(0xffe0d3c1)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x163b291a),
          blurRadius: 18,
          offset: Offset(0, 6),
        ),
      ],
    );

class StitchPainter extends CustomPainter {
  final Color color;
  final double radius;
  StitchPainter(this.color, this.radius);
  @override
  void paint(Canvas canvas, Size size) {
    final path =
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(5, 5, size.width - 10, size.height - 10),
            Radius.circular(radius),
          ),
        );
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 8) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + 4, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(StitchPainter old) =>
      color != old.color || radius != old.radius;
}

class ThreadMark extends StatelessWidget {
  const ThreadMark({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: thread,
      borderRadius: BorderRadius.circular(size * .28),
    ),
    child: CustomPaint(painter: _SpoolPainter()),
  );
}

class _SpoolPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 40, s.height / 40);
    final p =
        Paint()
          ..color = surface
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(10, 9, 17, 4),
        const Radius.circular(2),
      ),
      p,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(10, 26, 17, 4),
        const Radius.circular(2),
      ),
      p,
    );
    c.drawLine(const Offset(13, 13), const Offset(13, 26), p);
    c.drawLine(const Offset(24, 13), const Offset(24, 26), p);
    for (int y = 16; y <= 23; y += 3) {
      c.drawLine(Offset(13, y.toDouble()), Offset(24, y - 1.0), p);
    }
    c.drawPath(
      Path()
        ..moveTo(24, 22)
        ..cubicTo(35, 22, 27, 33, 34, 30),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
