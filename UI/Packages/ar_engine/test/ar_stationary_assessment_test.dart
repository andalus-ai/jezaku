import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 26, 4);

  List<ARSensorObservation> accelerometers({
    int count = 12,
    double x = 0,
    double y = 9.80665,
    double z = 0,
    int start = 1000000000,
  }) =>
      List.generate(
        count,
        (i) => ARSensorObservation(
          kind: ARSensorObservationKind.accelerometer,
          observedAt: now,
          x: x,
          y: y,
          z: z,
          unit: ARSensorObservationUnit.metresPerSecondSquared,
          sourceTimestampNanos: start + i * 20000000,
        ),
      );

  List<ARSensorObservation> gyroscopes({
    int count = 12,
    double x = 0.01,
    double y = -0.005,
    double z = 0.002,
    int start = 1000000000,
  }) =>
      List.generate(
        count,
        (i) => ARSensorObservation(
          kind: ARSensorObservationKind.gyroscope,
          observedAt: now,
          x: x,
          y: y,
          z: z,
          unit: ARSensorObservationUnit.radiansPerSecond,
          sourceTimestampNanos: start + i * 20000000,
        ),
      );

  group('ARStationaryAssessment', () {
    test('returns a bounded gyro bias candidate for a stable stationary window', () {
      final result = ARStationaryAssessment.assess(
        accelerometerSamples: accelerometers(),
        gyroscopeSamples: gyroscopes(),
        now: now,
      );
      expect(result.state, ARStationaryState.stationary);
      expect(result.reason, ARStationaryReason.assessedStationary);
      expect(result.hasBiasCandidate, isTrue);
      expect(result.gyroBiasRadiansPerSecond!.x, closeTo(0.01, 1e-9));
      expect(result.gyroBiasRadiansPerSecond!.y, closeTo(-0.005, 1e-9));
      expect(result.gyroBiasRadiansPerSecond!.z, closeTo(0.002, 1e-9));
    });

    test('does not produce a bias candidate when device is rotating', () {
      final result = ARStationaryAssessment.assess(
        accelerometerSamples: accelerometers(),
        gyroscopeSamples: gyroscopes(z: 0.2),
        now: now,
      );
      expect(result.state, ARStationaryState.moving);
      expect(result.reason, ARStationaryReason.gyroRateAboveThreshold);
      expect(result.gyroBiasRadiansPerSecond, isNull);
    });

    test('rejects incomplete, mismatched and misaligned windows', () {
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: accelerometers(count: 4),
          gyroscopeSamples: gyroscopes(count: 4),
          now: now,
        ).reason,
        ARStationaryReason.insufficientSamples,
      );
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: accelerometers(),
          gyroscopeSamples: gyroscopes(count: 11),
          now: now,
        ).reason,
        ARStationaryReason.sampleCountMismatch,
      );
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: accelerometers(),
          gyroscopeSamples: gyroscopes(start: 2000000000),
          now: now,
        ).reason,
        ARStationaryReason.excessiveSensorSkew,
      );
    });

    test('rejects stale, future, missing and regressing timestamps', () {
      final stale = accelerometers().map((sample) => ARSensorObservation(
        kind: sample.kind,
        observedAt: now.subtract(const Duration(seconds: 1)),
        x: sample.x, y: sample.y, z: sample.z,
        unit: sample.unit,
        sourceTimestampNanos: sample.sourceTimestampNanos,
      )).toList();
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: stale,
          gyroscopeSamples: gyroscopes(),
          now: now,
        ).reason,
        ARStationaryReason.staleObservation,
      );

      final missing = gyroscopes().map((sample) => ARSensorObservation(
        kind: sample.kind, observedAt: sample.observedAt,
        x: sample.x, y: sample.y, z: sample.z, unit: sample.unit,
      )).toList();
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: accelerometers(),
          gyroscopeSamples: missing,
          now: now,
        ).reason,
        ARStationaryReason.missingNativeTimestamp,
      );

      final regressing = gyroscopes().toList()
        ..[5] = gyroscopes()[4];
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: accelerometers(),
          gyroscopeSamples: regressing,
          now: now,
        ).reason,
        ARStationaryReason.timestampRegression,
      );
    });

    test('rejects non-gravity acceleration and unstable acceleration', () {
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: accelerometers(y: 15),
          gyroscopeSamples: gyroscopes(),
          now: now,
        ).reason,
        ARStationaryReason.accelerationMagnitudeOutsideGravity,
      );
      final varying = accelerometers().toList();
      varying[6] = ARSensorObservation(
        kind: ARSensorObservationKind.accelerometer,
        observedAt: now,
        x: 0, y: 10.8, z: 0,
        unit: ARSensorObservationUnit.metresPerSecondSquared,
        sourceTimestampNanos: 1120000000,
      );
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: varying,
          gyroscopeSamples: gyroscopes(),
          now: now,
        ).reason,
        ARStationaryReason.accelerationMagnitudeUnstable,
      );
    });


    test('rejects oscillating gyro vectors with near-zero mean', () {
      final varying = gyroscopes().toList();
      for (var i = 0; i < varying.length; i++) {
        varying[i] = ARSensorObservation(
          kind: ARSensorObservationKind.gyroscope,
          observedAt: now,
          x: i.isEven ? 0.1 : -0.1,
          y: 0,
          z: 0,
          unit: ARSensorObservationUnit.radiansPerSecond,
          sourceTimestampNanos: 1000000000 + i * 20000000,
        );
      }
      final result = ARStationaryAssessment.assess(
        accelerometerSamples: accelerometers(),
        gyroscopeSamples: varying,
        now: now,
      );
      expect(result.state, ARStationaryState.moving);
      expect(result.reason, ARStationaryReason.gyroRateUnstable);
      expect(result.gyroBiasRadiansPerSecond, isNull);
    });

    test('rejects invalid units and non-finite values', () {
      final wrongUnit = gyroscopes().map((sample) => ARSensorObservation(
        kind: sample.kind, observedAt: sample.observedAt,
        x: sample.x, y: sample.y, z: sample.z,
        unit: ARSensorObservationUnit.microtesla,
        sourceTimestampNanos: sample.sourceTimestampNanos,
      )).toList();
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: accelerometers(),
          gyroscopeSamples: wrongUnit,
          now: now,
        ).reason,
        ARStationaryReason.invalidUnit,
      );
      final nonFinite = gyroscopes().toList();
      nonFinite[3] = ARSensorObservation(
        kind: ARSensorObservationKind.gyroscope,
        observedAt: now,
        x: double.nan, y: 0, z: 0,
        unit: ARSensorObservationUnit.radiansPerSecond,
        sourceTimestampNanos: 1060000000,
      );
      expect(
        ARStationaryAssessment.assess(
          accelerometerSamples: accelerometers(),
          gyroscopeSamples: nonFinite,
          now: now,
        ).reason,
        ARStationaryReason.nonFiniteValues,
      );
    });
  });
}
