import 'package:material_ui/material_ui.dart';

import 'reading_theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.palette, this.size = 40});

  final ReadingColors palette;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .29),
      gradient: LinearGradient(
        colors: [palette.glow, palette.tint],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: palette.border),
    ),
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _CatBraces(palette.accent)),
    ),
  );
}

class _CatBraces extends CustomPainter {
  const _CatBraces(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.7;
    final brace = Path()
      ..moveTo(18, 15)
      ..cubicTo(12, 15, 11, 18, 11, 23)
      ..lineTo(11, 27)
      ..quadraticBezierTo(11, 31, 7, 32)
      ..quadraticBezierTo(11, 33, 11, 37)
      ..lineTo(11, 41)
      ..cubicTo(11, 46, 12, 49, 18, 49);
    canvas.drawPath(brace, line);
    canvas.save();
    canvas.translate(64, 0);
    canvas.scale(-1, 1);
    canvas.drawPath(brace, line);
    canvas.restore();

    final face = Path()
      ..moveTo(20, 30)
      ..lineTo(21, 20)
      ..lineTo(28, 25)
      ..quadraticBezierTo(32, 23, 36, 25)
      ..lineTo(43, 20)
      ..lineTo(44, 30)
      ..cubicTo(50, 42, 40, 46, 32, 46)
      ..cubicTo(24, 46, 14, 42, 20, 30)
      ..close();
    canvas.drawPath(face, line);
    final point = Paint()..color = color;
    canvas.drawCircle(const Offset(26, 34), 1.6, point);
    canvas.drawCircle(const Offset(38, 34), 1.6, point);
    canvas.drawPath(
      Path()
        ..moveTo(30.6, 38)
        ..lineTo(33.4, 38)
        ..lineTo(32, 39.5)
        ..close(),
      point,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CatBraces oldDelegate) => oldDelegate.color != color;
}
