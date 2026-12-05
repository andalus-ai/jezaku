import 'package:ar_engine/ar_engine.dart';
import 'package:flutter/painting.dart' show Offset, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_radar_geometry.dart';

ARMemoryProjection _anchor({
  String id = 'a',
  bool isPrivate = false,
  double gpsAccuracyMeters = 3,
  bool visible = true,
  double distanceMeters = 12,
  double bearingDegrees = 0,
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
      distanceMeters: distanceMeters,
      horizontalDistanceMeters: distanceMeters,
      bearingDegrees: bearingDegrees,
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
  group('relativeBearingDegrees', () {
    test('is zero when already facing the bearing', () {
      expect(relativeBearingDegrees(90, 90), 0);
    });

    test('is positive to the right and negative to the left', () {
      expect(relativeBearingDegrees(100, 90), 10);
      expect(relativeBearingDegrees(80, 90), -10);
    });

    test('wraps across north by the short way', () {
      expect(relativeBearingDegrees(350, 10), -20);
      expect(relativeBearingDegrees(10, 350), 20);
    });

    test('stays within -180..180', () {
      for (var bearing = 0.0; bearing < 360; bearing += 37) {
        for (var heading = 0.0; heading < 360; heading += 41) {
          final relative = relativeBearingDegrees(bearing, heading);
          expect(relative, inInclusiveRange(-180, 180));
        }
      }
    });
  });

  group('turnLabel', () {
    test('words the angle', () {
      expect(turnLabel(0), 'Ahead');
      expect(turnLabel(-15), 'Ahead');
      expect(turnLabel(30), 'Slight right');
      expect(turnLabel(-30), 'Slight left');
      expect(turnLabel(90), 'Turn right');
      expect(turnLabel(-90), 'Turn left');
      expect(turnLabel(170), 'Behind you');
      expect(turnLabel(-170), 'Behind you');
    });
  });

  group('arRadarOffsetFor', () {
    const size = Size(108, 108);

    test('zero fraction is the centre', () {
      final offset = arRadarOffsetFor(
        size: size,
        radiusFraction: 0,
        bearingDegrees: 123,
      );

      expect(offset.dx, closeTo(54, 1e-9));
      expect(offset.dy, closeTo(54, 1e-9));
    });

    test('bearing 0 is straight up, 90 is right, 180 is down', () {
      Offset at(double bearing) => arRadarOffsetFor(
            size: size,
            radiusFraction: 1,
            bearingDegrees: bearing,
          );

      expect(at(0).dx, closeTo(54, 1e-9));
      expect(at(0).dy, closeTo(9, 1e-9));
      expect(at(90).dx, closeTo(99, 1e-9));
      expect(at(90).dy, closeTo(54, 1e-9));
      expect(at(180).dy, closeTo(99, 1e-9));
    });

    test('keeps a 9 px margin to the rim on a non-square radar', () {
      final offset = arRadarOffsetFor(
        size: const Size(200, 100),
        radiusFraction: 1,
        bearingDegrees: 90,
      );

      expect(offset.dx, closeTo(100 + 41, 1e-9));
    });
  });

  group('radarRadiusFraction', () {
    test('is the share of the radar radius', () {
      expect(radarRadiusFraction(_anchor(distanceMeters: 10), 20), 0.5);
    });

    test('never sits on the centre dot', () {
      expect(radarRadiusFraction(_anchor(distanceMeters: 0), 20), 0.12);
    });

    test('never goes past the rim', () {
      expect(radarRadiusFraction(_anchor(distanceMeters: 500), 20), 1);
    });
  });
}
