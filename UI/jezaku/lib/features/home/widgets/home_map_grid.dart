import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

class HomeMapGridPainter extends CustomPainter {
  const HomeMapGridPainter({
    required this.lineColor,
    required this.primaryColor,
  });

  final Color lineColor;
  final Color primaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    final ringPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.24)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final axisPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.18)
      ..strokeWidth = 1;

    for (var x = 0.0; x < size.width; x += 42) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (var y = 0.0; y < size.height; y += 42) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    final center = Offset(size.width / 2, size.height / 2);
    final radius = homeMapRadiusFor(size);
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      axisPaint,
    );
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      axisPaint,
    );
    canvas.drawCircle(center, radius / 3, ringPaint);
    canvas.drawCircle(center, radius * 2 / 3, ringPaint);
    canvas.drawCircle(center, radius, ringPaint);
  }

  @override
  bool shouldRepaint(covariant HomeMapGridPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor ||
        oldDelegate.primaryColor != primaryColor;
  }
}

double homeMapRadiusFor(Size size) => math.min(size.width, size.height) * 0.42;
