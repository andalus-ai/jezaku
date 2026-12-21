import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_device_sensor_reader.dart';
import 'package:jejaku/features/camera/services/capture_fix_improvement.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';

const _lat = 1.5;
const _lon = 103.7;

CaptureSensorSnapshot _staged({
  double accuracy = 12,
  double? altitudeAccuracy,
}) {
  return CaptureSensorSnapshot(
    latitude: _lat,
    longitude: _lon,
    altitudeMeters: 20,
    headingDegrees: 90,
    pitchDegrees: 0,
    rollDegrees: 0,
    gpsAccuracyMeters: accuracy,
    altitudeAccuracyMeters: altitudeAccuracy,
    anchorType: 'AR viewer geo/orientation',
    captureSource: 'AR snapshot + GPS',
  );
}

/// A fix [eastMeters] east of the staged position.
CaptureLocationFix _fix({
  double accuracy = 4,
  double eastMeters = 0,
  double altitude = 25,
  double? altitudeAccuracy,
}) {
  return CaptureLocationFix(
    latitude: _lat,
    longitude: _lon + eastMeters / (111320 * 0.99966),
    altitudeMeters: altitude,
    gpsAccuracyMeters: accuracy,
    altitudeAccuracyMeters: altitudeAccuracy,
  );
}

class _FakeReader extends CaptureDeviceSensorReader {
  _FakeReader(this.fix);

  final CaptureLocationFix? fix;
  int reads = 0;

  @override
  Future<CaptureLocationFix?> readLocationFix(
    CaptureSensorSnapshot fallback,
  ) async {
    reads++;
    return fix;
  }
}

void main() {
  group('decideFixImprovement', () {
    test('adopts a more accurate fix at the same place', () {
      final result = decideFixImprovement(
        staged: _staged(),
        fresh: _fix(accuracy: 4, eastMeters: 3),
      );

      expect(result.outcome, FixImprovementOutcome.improved);
      expect(result.snapshot!.gpsAccuracyMeters, 4);
      expect(result.snapshot!.longitude, greaterThan(_lon));
    });

    test('keeps the stored altitude unless the new one comes with accuracy',
        () {
      final without = decideFixImprovement(
        staged: _staged(altitudeAccuracy: 6),
        fresh: _fix(altitude: 99),
      );
      expect(without.snapshot!.altitudeMeters, 20);
      expect(without.snapshot!.altitudeAccuracyMeters, 6);

      final withAccuracy = decideFixImprovement(
        staged: _staged(altitudeAccuracy: 6),
        fresh: _fix(altitude: 99, altitudeAccuracy: 3),
      );
      expect(withAccuracy.snapshot!.altitudeMeters, 99);
      expect(withAccuracy.snapshot!.altitudeAccuracyMeters, 3);
    });

    test('ignores a fix that is not more accurate', () {
      for (final accuracy in [12.0, 20.0]) {
        final result = decideFixImprovement(
          staged: _staged(),
          fresh: _fix(accuracy: accuracy),
        );
        expect(result.outcome, FixImprovementOutcome.notBetter);
        expect(result.snapshot, isNull);
      }
    });

    test('ignores a better fix when the person has moved away', () {
      final result = decideFixImprovement(
        staged: _staged(accuracy: 12),
        fresh: _fix(accuracy: 4, eastMeters: 30),
      );

      expect(result.outcome, FixImprovementOutcome.movedAway);
      expect(result.snapshot, isNull);
    });

    test('accepts a fix right at the edge of the combined uncertainty', () {
      final result = decideFixImprovement(
        staged: _staged(accuracy: 12),
        fresh: _fix(accuracy: 4, eastMeters: 15),
      );

      expect(result.outcome, FixImprovementOutcome.improved);
    });

    test('reports an unavailable device fix', () {
      final result = decideFixImprovement(staged: _staged(), fresh: null);

      expect(result.outcome, FixImprovementOutcome.unavailable);
    });

    test('never turns sample coordinates into a "better" fix', () {
      // The built-in sample position is far from any real fix.
      const sample = CaptureSensorSnapshot(
        latitude: -6.9175,
        longitude: 107.6191,
        altitudeMeters: 714.2,
        headingDegrees: 245,
        pitchDegrees: -2,
        rollDegrees: 0.4,
        gpsAccuracyMeters: 12,
        anchorType: 'Hybrid geo/orientation',
        captureSource: 'GPS + compass + gyro',
      );

      final result = decideFixImprovement(staged: sample, fresh: _fix());

      expect(result.outcome, FixImprovementOutcome.movedAway);
      expect(result.snapshot, isNull);
    });
  });

  group('captureSessionProvider.improveStagedLocationFix', () {
    ProviderContainer container(_FakeReader reader) {
      final c = ProviderContainer(
        overrides: [captureDeviceSensorReaderProvider.overrideWithValue(reader)],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('with nothing staged there is nothing to improve', () async {
      final reader = _FakeReader(_fix());
      final c = container(reader);

      final outcome = await c
          .read(captureSessionProvider.notifier)
          .improveStagedLocationFix();

      expect(outcome, FixImprovementOutcome.noReference);
      expect(reader.reads, 0);
    });

    test('stores a better fix on the staged capture', () async {
      final reader = _FakeReader(_fix(accuracy: 4, eastMeters: 2));
      final c = container(reader);
      final notifier = c.read(captureSessionProvider.notifier);
      notifier.updatePreviewPose(
        latitude: _lat,
        longitude: _lon,
        gpsAccuracyMeters: 12,
      );
      notifier.stageCurrentCapture(capturedAt: DateTime(2026));

      final outcome = await notifier.improveStagedLocationFix();

      expect(outcome, FixImprovementOutcome.improved);
      final staged = c.read(captureSessionProvider).capturedSnapshot!;
      expect(staged.gpsAccuracyMeters, 4);
      expect(reader.reads, 1);
    });

    test('leaves the capture alone when the device has no fix', () async {
      final reader = _FakeReader(null);
      final c = container(reader);
      final notifier = c.read(captureSessionProvider.notifier);
      notifier.updatePreviewPose(
        latitude: _lat,
        longitude: _lon,
        gpsAccuracyMeters: 12,
      );
      notifier.stageCurrentCapture(capturedAt: DateTime(2026));

      final outcome = await notifier.improveStagedLocationFix();

      expect(outcome, FixImprovementOutcome.unavailable);
      expect(
        c.read(captureSessionProvider).capturedSnapshot!.gpsAccuracyMeters,
        12,
      );
    });
  });
}
