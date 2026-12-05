import 'dart:math' as math;

import 'package:flutter/painting.dart' show Offset, Size;
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';

/// The angle to turn, in degrees from -180 (left) to 180 (right), to face
/// [bearingDegrees] when the viewer is looking along [headingDegrees].
double relativeBearingDegrees(double bearingDegrees, double headingDegrees) {
  return ((bearingDegrees - headingDegrees + 540) % 360) - 180;
}

/// Spoken-style direction for a relative angle (see [relativeBearingDegrees]).
String turnLabel(double relativeDegrees) {
  final absoluteDegrees = relativeDegrees.abs();
  if (absoluteDegrees <= 15) {
    return 'Ahead';
  }
  if (absoluteDegrees <= 60) {
    return relativeDegrees >= 0 ? 'Slight right' : 'Slight left';
  }
  if (absoluteDegrees <= 125) {
    return relativeDegrees >= 0 ? 'Turn right' : 'Turn left';
  }
  return 'Behind you';
}

/// Where a radar dot sits inside a radar of [size]: [radiusFraction] of the
/// way from the centre to the rim, at [bearingDegrees] clockwise from "up".
/// The rim keeps a 9 px margin so dots never clip.
Offset arRadarOffsetFor({
  required Size size,
  required double radiusFraction,
  required double bearingDegrees,
}) {
  final center = Offset(size.width / 2, size.height / 2);
  final radius = (math.min(size.width, size.height) / 2 - 9) * radiusFraction;
  final radians = bearingDegrees * math.pi / 180;
  return center +
      Offset(math.sin(radians) * radius, -math.cos(radians) * radius);
}

/// How far out a frame is drawn: its horizontal distance as a fraction of the
/// radar's [radiusMeters], never closer than 0.12 (so it stays off the centre
/// dot) and never beyond the rim.
double radarRadiusFraction(ARMemoryProjection anchor, double radiusMeters) {
  return (anchor.projection.horizontalDistanceMeters / radiusMeters)
      .clamp(0.12, 1)
      .toDouble();
}
