import 'dart:math';

import 'package:material_ui/material_ui.dart';

const navy = Color(0xFF0A1428);
const gold = Color(0xFFD4A854);
const emerald = Color(0xFF1F7A5C);

ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: dark ? gold : emerald,
        brightness: brightness,
      ).copyWith(
        primary: dark ? gold : emerald,
        onPrimary: dark ? navy : Colors.white,
        surface: dark ? navy : const Color(0xFFFAF7F0),
      );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: dark ? const Color(0xFF14213D) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 52)),
    ),
  );
}

/// A faint pattern of eight-pointed stars.
class StarPattern extends CustomPainter {
  const StarPattern(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 72.0, radius = 30.0;
    for (var y = 0.0; y < size.height + step; y += step) {
      for (var x = 0.0; x < size.width + step; x += step) {
        for (final turn in [0.0, pi / 4]) {
          final path = Path();
          for (var i = 0; i < 4; i++) {
            final a = turn + i * pi / 2;
            final p = Offset(x + radius * cos(a), y + radius * sin(a));
            i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path..close(), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(StarPattern old) => old.color != color;
}
