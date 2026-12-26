import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 26, 4);

  ARSensorObservation accel({
    double x = 0,
    double y = 9.80665,
    double z = 0,
    int timestamp = 1000000000,
    DateTime? observedAt,
  }) =>
      ARSensorObservation(
        kind: ARSensorObservationKind.accelerometer,
        observedAt: observedAt ?? now,
        x: x,
        y: y,
        z: z,
        unit: ARSensorObservationUnit.metresPerSecondSquared,
        sourceTimestampNanos: timestamp,
      );

  ARSensorObservation gyro({
    double x = 0,
    double y = 0,
    double z = 0,
    int timestamp = 1000000000,
    DateTime? observedAt,
  }) =>
      ARSensorObservation(
        kind: ARSensorObservationKind.gyroscope,
        observedAt: observedAt ?? now,
        x: x,
        y: y,
        z: z,
        unit: ARSensorObservationUnit.radiansPerSecond,
        sourceTimestampNanos: timestamp,
      );

  group('ARDeviceOrientationEstimator', () {
    test('initializes a gravity-aligned orientation without a yaw claim', () {
      final estimator = ARDeviceOrientationEstimator();
      final result = estimator.update(
        accelerometer: accel(),
        gyroscope: gyro(),
        now: now,
      );
      expect(result.phase, ARDeviceOrientationPhase.gravityReferenced);
      expect(result.reason, ARDeviceOrientationReason.initialized);
      expect(result.deviceToWorld.length, closeTo(1, 1e-9));
      expect(
        result.deviceToWorld.rotateVector(ARVector3.up).y,
        closeTo(1, 1e-6),
      );
    });

    test('integrates gyroscope angular velocity over monotonic time', () {
      final estimator = ARDeviceOrientationEstimator(tiltCorrectionGain: 0);
      estimator.update(
        accelerometer: accel(),
        gyroscope: gyro(),
        now: now,
      );
      final result = estimator.update(
        accelerometer: accel(timestamp: 1100000000),
        gyroscope: gyro(z: 1, timestamp: 1100000000),
        now: now,
      );
      expect(result.reason, ARDeviceOrientationReason.updated);
      expect(result.phase, ARDeviceOrientationPhase.gyroPropagated);
      expect(result.deviceToWorld.angle, closeTo(0.1, 1e-6));
      expect(result.tiltCorrectionApplied, isFalse);
    });

    test('applies gravity correction when acceleration is gravity-like', () {
      final estimator = ARDeviceOrientationEstimator();
      estimator.update(
        accelerometer: accel(),
        gyroscope: gyro(),
        now: now,
      );
      final result = estimator.update(
        accelerometer: accel(timestamp: 1010000000),
        gyroscope: gyro(timestamp: 1010000000),
        now: now,
      );
      expect(result.reason, ARDeviceOrientationReason.updated);
      expect(result.tiltCorrectionApplied, isTrue);
    });

    test('does not apply gravity correction during strong linear acceleration', () {
      final estimator = ARDeviceOrientationEstimator();
      estimator.update(
        accelerometer: accel(),
        gyroscope: gyro(),
        now: now,
      );
      final result = estimator.update(
        accelerometer: accel(y: 20, timestamp: 1010000000),
        gyroscope: gyro(timestamp: 1010000000),
        now: now,
      );
      expect(
        result.reason,
        ARDeviceOrientationReason.accelerationNotGravityLike,
      );
      expect(result.phase, ARDeviceOrientationPhase.degraded);
      expect(result.tiltCorrectionApplied, isFalse);
    });

    test('rejects stale, future and mismatched sensor inputs', () {
      final estimator = ARDeviceOrientationEstimator();
      expect(
        estimator.update(
          accelerometer: accel(observedAt: now.subtract(const Duration(seconds: 1))),
          gyroscope: gyro(),
          now: now,
        ).reason,
        ARDeviceOrientationReason.staleObservation,
      );
      expect(
        estimator.update(
          accelerometer: accel(observedAt: now.add(const Duration(milliseconds: 1))),
          gyroscope: gyro(),
          now: now,
        ).reason,
        ARDeviceOrientationReason.futureObservation,
      );
      expect(
        estimator.update(
          accelerometer: accel(),
          gyroscope: gyro(timestamp: 1040000000),
          now: now,
        ).reason,
        ARDeviceOrientationReason.excessiveSensorSkew,
      );
    });

    test('requires native timestamps and rejects timestamp regression', () {
      final missing = ARSensorObservation(
        kind: ARSensorObservationKind.gyroscope,
        observedAt: now,
        x: 0, y: 0, z: 0,
        unit: ARSensorObservationUnit.radiansPerSecond,
      );
      expect(
        ARDeviceOrientationEstimator().update(
          accelerometer: accel(),
          gyroscope: missing,
          now: now,
        ).reason,
        ARDeviceOrientationReason.missingNativeTimestamp,
      );
      final estimator = ARDeviceOrientationEstimator();
      estimator.update(accelerometer: accel(), gyroscope: gyro(), now: now);
      expect(
        estimator.update(
          accelerometer: accel(timestamp: 1000000000),
          gyroscope: gyro(timestamp: 1000000000),
          now: now,
        ).reason,
        ARDeviceOrientationReason.timestampRegression,
      );
    });

    test('does not integrate across long gaps and supports explicit reset', () {
      final estimator = ARDeviceOrientationEstimator();
      estimator.update(accelerometer: accel(), gyroscope: gyro(), now: now);
      final gap = estimator.update(
        accelerometer: accel(timestamp: 1200000000),
        gyroscope: gyro(timestamp: 1200000000),
        now: now,
      );
      expect(
        gap.reason,
        ARDeviceOrientationReason.excessiveIntegrationInterval,
      );
      expect(gap.phase, ARDeviceOrientationPhase.degraded);
      estimator.reset();
      expect(estimator.phase, ARDeviceOrientationPhase.uninitialized);
      expect(estimator.deviceToWorld.x, 0);
      expect(estimator.deviceToWorld.y, 0);
      expect(estimator.deviceToWorld.z, 0);
      expect(estimator.deviceToWorld.w, 1);
    });

    test('does not re-reference after a gap during linear acceleration', () {
      final estimator = ARDeviceOrientationEstimator();
      estimator.update(accelerometer: accel(), gyroscope: gyro(), now: now);
      final result = estimator.update(
        accelerometer: accel(y: 20, timestamp: 1200000000),
        gyroscope: gyro(timestamp: 1200000000),
        now: now,
      );
      expect(
        result.reason,
        ARDeviceOrientationReason.accelerationNotGravityLike,
      );
      expect(result.deviceToWorld.x, 0);
      expect(result.deviceToWorld.y, 0);
      expect(result.deviceToWorld.z, 0);
      expect(result.deviceToWorld.w, 1);
    });

    test('rejects invalid units and non-finite values', () {
      final wrongUnit = ARSensorObservation(
        kind: ARSensorObservationKind.gyroscope,
        observedAt: now,
        x: 0, y: 0, z: 0,
        unit: ARSensorObservationUnit.microtesla,
        sourceTimestampNanos: 1000000000,
      );
      expect(
        ARDeviceOrientationEstimator().update(
          accelerometer: accel(),
          gyroscope: wrongUnit,
          now: now,
        ).reason,
        ARDeviceOrientationReason.invalidUnit,
      );
      expect(
        ARDeviceOrientationEstimator().update(
          accelerometer: accel(x: double.nan),
          gyroscope: gyro(),
          now: now,
        ).reason,
        ARDeviceOrientationReason.nonFiniteValues,
      );
    });
  });
}
