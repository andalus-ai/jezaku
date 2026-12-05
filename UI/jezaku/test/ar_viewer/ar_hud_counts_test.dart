import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_hud_counts.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

ARMemoryProjection _anchor({
  String id = 'a',
  bool isPrivate = false,
  double gpsAccuracyMeters = 3,
  bool visible = true,
}) {
  final memory = AnchorMemory(
    id: id,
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
  group('ARHudCounts', () {
    test('counts every nearby frame outside a trail', () {
      final counts = ARHudCounts.of(
        anchors: [
          _anchor(id: 'a'),
          _anchor(id: 'b', visible: false),
          _anchor(id: 'c', gpsAccuracyMeters: 20),
        ],
        totalAnchors: 5,
        trailStopNumbers: const {},
      );

      expect(counts.isWallTrail, isFalse);
      expect(counts.total, 5);
      expect(counts.visible, 2);
      expect(counts.reliable, 3);
      expect(counts.review, 1);
      expect(counts.inViewLabel, '2/5 in view');
      expect(counts.reliableLabel, '3 reliable');
      expect(counts.reviewLabel, '1 review');
    });

    test('counts only the trail stops during a wall trail', () {
      final counts = ARHudCounts.of(
        anchors: [
          _anchor(id: 'a'),
          _anchor(id: 'b', visible: false),
          _anchor(id: 'c', gpsAccuracyMeters: 20),
        ],
        totalAnchors: 9,
        trailStopNumbers: const {'a': 1, 'b': 2},
      );

      expect(counts.isWallTrail, isTrue);
      expect(counts.total, 2);
      expect(counts.visible, 1);
      expect(counts.review, 0);
      expect(counts.inViewLabel, '1/2 trail in view');
    });

    test('is all zeros with no frames', () {
      final counts = ARHudCounts.of(
        anchors: const [],
        totalAnchors: 0,
        trailStopNumbers: const {},
      );

      expect(counts.inViewLabel, '0/0 in view');
      expect(counts.reliableLabel, '0 reliable');
      expect(counts.review, 0);
    });
  });
}
