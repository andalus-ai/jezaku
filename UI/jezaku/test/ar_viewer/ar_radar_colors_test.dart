import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_radar_colors.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

ARMemoryProjection _anchor({
  bool isPrivate = false,
  double gpsAccuracyMeters = 3,
  bool visible = true,
}) {
  final memory = AnchorMemory(
    id: 'a',
    title: 'Frame a',
    caption: '',
    distanceLabel: '12 m',
    capturedAgo: 'today',
    locationLabel: 'Bandung',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    isPrivate: isPrivate,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: gpsAccuracyMeters,
      anchorType: 'geospatial',
      captureSource: 'test',
    ),
  );
  return ARMemoryProjection(
    memory: memory,
    projection: JejakuAnchorProjection(
      anchor: memory.toJejakuGeoAnchor(),
      localPosition: const ARVector3(0, 0, -12),
      distanceMeters: 12,
      horizontalDistanceMeters: 12,
      bearingDegrees: 0,
      relativeHeadingDegrees: 0,
      relativePitchDegrees: 0,
      alignmentX: 0,
      alignmentY: 0,
      isInFront: true,
      isWithinFov: visible,
      isWithinRange: true,
      assessment: const JejakuPlacementAssessment(
        quality: JejakuPlacementQuality.stable,
        score: 0.8,
      ),
    ),
  );
}

void main() {
  group('radarDotColor', () {
    test('the focused frame always stands out', () {
      final anchor = _anchor(isPrivate: true, gpsAccuracyMeters: 20);

      expect(radarDotColor(anchor, true), Colors.cyanAccent.shade100);
    });

    test('a frame needing calibration is flagged before privacy', () {
      final anchor = _anchor(isPrivate: true, gpsAccuracyMeters: 20);

      expect(radarDotColor(anchor, false), Colors.redAccent.shade100);
    });

    test('a private frame is amber', () {
      expect(radarDotColor(_anchor(isPrivate: true), false), Colors.amberAccent);
    });

    test('a frame in view is light blue, one out of view is dimmed', () {
      expect(radarDotColor(_anchor(), false), Colors.lightBlueAccent);
      expect(radarDotColor(_anchor(visible: false), false), Colors.white54);
    });
  });
}
