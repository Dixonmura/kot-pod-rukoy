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
      child: CustomPaint(painter: _CatBraces(palette.accent, palette.surface)),
    ),
  );
}

class _CatBraces extends CustomPainter {
  const _CatBraces(this.ink, this.fur);

  final Color ink;
  final Color fur;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3.1;
    final brace = Path()
      ..moveTo(17.6, 15.6)
      ..cubicTo(12.2, 15.6, 11.1, 19, 11.1, 23.2)
      ..lineTo(11.1, 27)
      ..quadraticBezierTo(11.1, 30.8, 7, 32)
      ..quadraticBezierTo(11.1, 33.3, 11.1, 37)
      ..lineTo(11.1, 40.8)
      ..cubicTo(11.1, 45.3, 12.5, 48.4, 17.6, 48.4);
    canvas.drawPath(brace, line);
    canvas.save();
    canvas.translate(64, 0);
    canvas.scale(-1, 1);
    canvas.drawPath(brace, line);
    canvas.restore();

    final face = Path()
      ..moveTo(20.8, 30.8)
      ..lineTo(21, 19.5)
      ..quadraticBezierTo(21.1, 17.9, 22.5, 18.9)
      ..lineTo(28.3, 23.7)
      ..quadraticBezierTo(32, 22.1, 36.4, 23.7)
      ..lineTo(42.4, 18.1)
      ..quadraticBezierTo(43.7, 17, 43.9, 18.8)
      ..lineTo(44.8, 30.7)
      ..cubicTo(51.1, 41.4, 41.9, 46.7, 32.5, 46.7)
      ..cubicTo(23.3, 46.7, 14.9, 41.8, 20.8, 30.8)
      ..close();
    canvas.drawPath(face, Paint()..color = fur);
    canvas.drawPath(face, line..strokeWidth = 2.6);

    const blush = Color(0xffdc7b9d);
    final cheeks = Paint()..color = blush;
    for (final x in [23.6, 41.2]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, 37.6), width: 4, height: 2),
        cheeks,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(23.4, 22)
        ..lineTo(26.9, 25)
        ..lineTo(23.4, 27.1)
        ..close()
        ..moveTo(41.8, 21.4)
        ..lineTo(38.5, 24.8)
        ..lineTo(42.3, 26.3)
        ..close(),
      cheeks,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(27, 34), width: 4.2, height: 4.7),
      Paint()..color = ink,
    );
    canvas.drawPath(
      Path()
        ..moveTo(36.4, 34.6)
        ..quadraticBezierTo(38.5, 32.2, 40.5, 34.6)
        ..moveTo(30.2, 39.2)
        ..quadraticBezierTo(32.2, 41.4, 34.6, 39),
      line..strokeWidth = 1.65,
    );
    canvas.drawPath(
      Path()
        ..moveTo(46.9, 7.7)
        ..quadraticBezierTo(47.6, 11, 50.8, 11.7)
        ..quadraticBezierTo(47.6, 12.4, 46.9, 15.7)
        ..quadraticBezierTo(46.3, 12.4, 43.1, 11.7)
        ..quadraticBezierTo(46.3, 11, 46.9, 7.7)
        ..close(),
      cheeks,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CatBraces oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.fur != fur;
}
