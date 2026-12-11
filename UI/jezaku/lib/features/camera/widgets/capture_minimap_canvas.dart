import 'dart:math' as math;

import 'package:jejaku/features/camera/models/capture_minimap_dot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;

/// Invisible tap targets over the minimap dots.
class MinimapDotHitTargets extends StatelessWidget {
  const MinimapDotHitTargets({
    super.key,
    required this.dots,
    required this.radiusMeters,
    required this.onTap,
  });

  final List<CaptureMinimapDot> dots;
  final double radiusMeters;
  final ValueChanged<CaptureMinimapDot> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          children: [
            for (final dot in dots.reversed)
              _MinimapDotHitTarget(
                dot: dot,
                point: _minimapOffsetFor(
                  size: size,
                  radiusFraction: dot.radiusFractionFor(radiusMeters),
                  bearingDegrees: dot.bearingDegrees,
                ),
                onTap: () => onTap(dot),
              ),
          ],
        );
      },
    );
  }
}

class _MinimapDotHitTarget extends StatelessWidget {
  const _MinimapDotHitTarget({
    required this.dot,
    required this.point,
    required this.onTap,
  });

  final CaptureMinimapDot dot;
  final Offset point;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: point.dx - 14,
      top: point.dy - 14,
      child: Semantics(
        button: true,
        label: 'Preview ${dot.title}',
        child: Listener(
          key: ValueKey('minimap_dot_${dot.memoryId}'),
          behavior: HitTestBehavior.opaque,
          onPointerUp: (_) => onTap(),
          child: const SizedBox.square(dimension: 28),
        ),
      ),
    );
  }
}

/// One colour key of the minimap legend.
class MinimapLegend extends StatelessWidget {
  const MinimapLegend({
    super.key,
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: 6),
        ),
        const SizedBox(width: JzSpacing.xs),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: JzTypography.caption),
        ),
      ],
    );
  }
}

class MinimapPainter extends CustomPainter {
  const MinimapPainter({
    required this.dots,
    required this.wallLinkedMemoryIds,
    required this.headingDegrees,
    required this.colorScheme,
    required this.radiusMeters,
  });

  final List<CaptureMinimapDot> dots;
  final Set<String> wallLinkedMemoryIds;
  final double headingDegrees;
  final ColorScheme colorScheme;
  final double radiusMeters;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 8;
    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final headingPaint = Paint()
      ..color = Colors.greenAccent.withValues(alpha: 0.86)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final centerPaint = Paint()..color = Colors.white;

    canvas.drawCircle(center, radius, ringPaint);
    canvas.drawCircle(center, radius * 0.5, ringPaint);
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      ringPaint,
    );
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      ringPaint,
    );

    if (dots.length > 1) {
      final routePath = Path();
      for (var index = 0; index < dots.length; index++) {
        final dot = dots[index];
        final point = _minimapOffsetFor(
          size: size,
          radiusFraction: dot.radiusFractionFor(radiusMeters),
          bearingDegrees: dot.bearingDegrees,
        );
        if (index == 0) {
          routePath.moveTo(point.dx, point.dy);
        } else {
          routePath.lineTo(point.dx, point.dy);
        }
      }

      final routeShadowPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.46)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final routePaint = Paint()
        ..color = Colors.cyanAccent.withValues(alpha: 0.78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(routePath, routeShadowPaint);
      canvas.drawPath(routePath, routePaint);
    }

    if (headingDegrees.isFinite) {
      final headingOffset = _offsetFor(
        center: center,
        radius: radius * 0.76,
        bearingDegrees: headingDegrees,
      );
      canvas.drawLine(center, headingOffset, headingPaint);
    }
    canvas.drawCircle(center, 5, centerPaint);

    for (final dot in dots) {
      final point = _minimapOffsetFor(
        size: size,
        radiusFraction: dot.radiusFractionFor(radiusMeters),
        bearingDegrees: dot.bearingDegrees,
      );
      final fillPaint = Paint()
        ..color = dot.hasRecordingQualityIssue
            ? Colors.deepOrangeAccent
            : dot.needsCalibrationReview
                ? colorScheme.error
                : dot.isPrivate
                    ? Colors.amberAccent
                    : Colors.lightBlueAccent;
      final strokePaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      final wallLinkedPaint = Paint()
        ..color = Colors.cyanAccent.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      if (wallLinkedMemoryIds.contains(dot.memoryId)) {
        canvas.drawCircle(point, 8, wallLinkedPaint);
      }
      if (dot.hasRecordingQualityIssue) {
        final qualityRingPaint = Paint()
          ..color = Colors.deepOrangeAccent.withValues(alpha: 0.82)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5;
        canvas.drawCircle(point, 8.5, qualityRingPaint);
      }
      canvas.drawCircle(point, 5, fillPaint);
      canvas.drawCircle(point, 5, strokePaint);
    }
  }

  Offset _offsetFor({
    required Offset center,
    required double radius,
    required double bearingDegrees,
  }) {
    final radians = bearingDegrees * math.pi / 180;
    return center +
        Offset(math.sin(radians) * radius, -math.cos(radians) * radius);
  }

  @override
  bool shouldRepaint(covariant MinimapPainter oldDelegate) {
    return oldDelegate.dots != dots ||
        oldDelegate.wallLinkedMemoryIds != wallLinkedMemoryIds ||
        oldDelegate.headingDegrees != headingDegrees ||
        oldDelegate.colorScheme != colorScheme ||
        oldDelegate.radiusMeters != radiusMeters;
  }
}

Offset _minimapOffsetFor({
  required Size size,
  required double radiusFraction,
  required double bearingDegrees,
}) {
  final center = Offset(size.width / 2, size.height / 2);
  final radius = (math.min(size.width, size.height) / 2 - 8) * radiusFraction;
  final radians = bearingDegrees * math.pi / 180;
  return center +
      Offset(math.sin(radians) * radius, -math.cos(radians) * radius);
}
