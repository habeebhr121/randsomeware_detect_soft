import 'package:flutter/material.dart';

class BarChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint1 = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    final paint2 = Paint()
      ..color = const Color(0xFFA5B4FC)
      ..style = PaintingStyle.fill;

    final barWidth = (size.width - 160) / 8;
    final maxHeight = size.height - 40;

    final data = [
      [0.4, 0.2],
      [0.6, 0.25],
      [0.5, 0.15],
      [0.8, 0.3],
      [0.55, 0.2],
      [0.7, 0.25],
      [0.65, 0.22],
      [0.75, 0.28]
    ];

    final labels = ['12:00 AM', '02:00 AM', '04:00 AM', '06:03 AM', '08:30 AM'];

    for (int i = 0; i < data.length; i++) {
      final x = i * (barWidth + 8) + 8;
      final height1 = data[i][0] * maxHeight;
      final height2 = data[i][1] * maxHeight;

      final rrect1 = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, size.height - height1, barWidth, height1),
        const Radius.circular(6),
      );
      final rrect2 = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, size.height - height1 - height2, barWidth, height2),
        const Radius.circular(6),
      );

      canvas.drawRRect(rrect1, paint1);
      canvas.drawRRect(rrect2, paint2);
    }

    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    for (int i = 0; i < 5; i++) {
      textPainter.text = TextSpan(
        text: labels[i],
        style: TextStyle(
          fontSize: 11,
          color: Colors.grey[500],
          fontWeight: FontWeight.w500,
        ),
      );
      textPainter.layout();
      final xPos = i < data.length
          ? i * (barWidth + 8) + 8 + barWidth / 2 - textPainter.width / 2
          : (i * 1.5) * (barWidth + 8) + 8;
      textPainter.paint(
        canvas,
        Offset(xPos, size.height - 20),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
