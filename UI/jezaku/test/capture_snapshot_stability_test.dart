import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_metadata_service.dart';

CaptureSensorSnapshot _snapshot({
  double heading = 90,
  double accuracy = 2,
  double? altitudeAccuracy,
  double? headingSpread,
}) {
  return CaptureSensorSnapshot(
    latitude: -6.9175,
    longitude: 107.6191,
    altitudeMeters: 714,
    headingDegrees: heading,
    pitchDegrees: 0,
    rollDegrees: 0,
    gpsAccuracyMeters: accuracy,
    anchorType: 'Hybrid geo/orientation',
    captureSource: 'Device GPS + compass + accelerometer',
    altitudeAccuracyMeters: altitudeAccuracy,
    headingSpreadDegrees: headingSpread,
  );
}

void main() {
  group('heading stability', () {
    test('is unknown, not unstable, without a spread', () {
      final snapshot = _snapshot();
      expect(snapshot.isHeadingUnstable, isFalse);
      expect(snapshot.captureReadinessLevel, CaptureReadinessLevel.ready);
      expect(
        snapshot.captureGuidanceLabel,
        'Sensors aligned for precise AR placement.',
      );
    });

    test('a steady compass changes nothing', () {
      final snapshot = _snapshot(headingSpread: 2);
      expect(snapshot.isHeadingUnstable, isFalse);
      expect(snapshot.captureReadinessLevel, CaptureReadinessLevel.ready);
    });

    test('exactly at the limit is still steady', () {
      expect(
        _snapshot(
          headingSpread: CaptureSensorSnapshot.unstableHeadingSpreadDegrees,
        ).isHeadingUnstable,
        isFalse,
      );
    });

    test('a swinging compass asks for calibration and says why', () {
      final snapshot = _snapshot(headingSpread: 12);
      expect(snapshot.isHeadingUnstable, isTrue);
      expect(snapshot.captureReadinessLevel, CaptureReadinessLevel.calibrate);
      expect(
        snapshot.captureGuidanceLabel,
        'Compass is swinging. Hold still or move away from metal.',
      );
    });

    test('a missing compass is reported as missing, not as swinging', () {
      final snapshot = _snapshot(heading: double.nan, headingSpread: 30);
      expect(snapshot.isHeadingUnstable, isFalse);
      expect(
        snapshot.captureGuidanceLabel,
        'Rotate slowly until compass locks.',
      );
    });

    test('a swinging compass lowers the placement confidence', () {
      expect(
        _snapshot(headingSpread: 12).placementConfidencePercent,
        lessThan(_snapshot(headingSpread: 2).placementConfidencePercent),
      );
    });

    test('poor GPS is still the first thing said', () {
      expect(
        _snapshot(accuracy: 20, headingSpread: 12).captureGuidanceLabel,
        'Move near open sky for better GPS.',
      );
    });
  });

  group('altitude accuracy', () {
    test('unknown is not uncertain', () {
      expect(_snapshot().isAltitudeUncertain, isFalse);
    });

    test('a rough height is flagged', () {
      expect(_snapshot(altitudeAccuracy: 15).isAltitudeUncertain, isFalse);
      expect(_snapshot(altitudeAccuracy: 15.1).isAltitudeUncertain, isTrue);
    });
  });

  test('copyWith keeps and replaces the new fields', () {
    final snapshot = _snapshot(altitudeAccuracy: 6, headingSpread: 3);
    expect(snapshot.copyWith(gpsAccuracyMeters: 5).altitudeAccuracyMeters, 6);
    expect(snapshot.copyWith(gpsAccuracyMeters: 5).headingSpreadDegrees, 3);
    expect(snapshot.copyWith(altitudeAccuracyMeters: 9).altitudeAccuracyMeters, 9);
    expect(snapshot.copyWith(headingSpreadDegrees: 1).headingSpreadDegrees, 1);
  });

  test('the preview snapshot carries both through from the fixes', () {
    final snapshot = const CaptureMetadataService().previewSnapshot(
      location: const CaptureLocationFix(
        latitude: -6.2,
        longitude: 106.8,
        altitudeMeters: 12,
        gpsAccuracyMeters: 4,
        altitudeAccuracyMeters: 7,
      ),
      orientation: const CaptureOrientationFix(
        headingDegrees: 10,
        pitchDegrees: 1,
        rollDegrees: 1,
        headingSpreadDegrees: 2.5,
      ),
    );
    expect(snapshot.altitudeAccuracyMeters, 7);
    expect(snapshot.headingSpreadDegrees, 2.5);
  });

  test('the built-in preview claims no accuracy it does not have', () {
    final snapshot = const CaptureMetadataService().previewSnapshot();
    expect(snapshot.altitudeAccuracyMeters, isNull);
    expect(snapshot.headingSpreadDegrees, isNull);
  });
}
