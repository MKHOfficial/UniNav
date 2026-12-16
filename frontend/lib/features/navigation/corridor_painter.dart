import 'package:material_ui/material_ui.dart';

class CorridorPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF253B53), Color(0xFF71869A), Color(0xFF182A40)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bg);

    final floor = Path()
      ..moveTo(0, size.height * .65)
      ..lineTo(size.width, size.height * .65)
      ..lineTo(size.width * 1.3, size.height)
      ..lineTo(-size.width * .3, size.height)
      ..close();
    canvas.drawPath(floor, Paint()..color = const Color(0xFF34485B));

    final wall = Paint()
      ..color = const Color(0xFF9BAAB8).withValues(alpha: .35);
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * .25, size.width * .16, size.height * .48),
      wall,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * .84,
        size.height * .25,
        size.width * .16,
        size.height * .48,
      ),
      wall,
    );

    final line = Paint()
      ..color = Colors.white.withValues(alpha: .16)
      ..strokeWidth = 2;
    canvas.drawLine(
      Offset(size.width * .5, size.height * .55),
      Offset(0, size.height),
      line,
    );
    canvas.drawLine(
      Offset(size.width * .5, size.height * .55),
      Offset(size.width, size.height),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
