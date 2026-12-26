import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime.utc(2026, 12, 26, 4);

  ARSensorObservation accel(DateTime at, int timestamp) => ARSensorObservation(
        kind: ARSensorObservationKind.accelerometer,
        observedAt: at,
        x: 0, y: 9.80665, z: 0,
        unit: ARSensorObservationUnit.metresPerSecondSquared,
        sourceTimestampNanos: timestamp,
      );

  ARSensorObservation gyro(DateTime at, int timestamp, {double z = 0.12}) =>
      ARSensorObservation(
        kind: ARSensorObservationKind.gyroscope,
        observedAt: at,
        x: 0, y: 0, z: z,
        unit: ARSensorObservationUnit.radiansPerSecond,
        sourceTimestampNanos: timestamp,
      );

  ARStationaryAssessment stationaryWindow(DateTime at, int baseNanos) {
    final accelerometers = <ARSensorObservation>[];
    final gyroscopes = <ARSensorObservation>[];
    for (var i = 0; i < 10; i++) {
      final stamp = baseNanos + i * 10000000;
      accelerometers.add(accel(at, stamp));
      gyroscopes.add(gyro(at, stamp, z: 0.02));
    }
    return ARStationaryAssessment.assess(
      accelerometerSamples: accelerometers,
      gyroscopeSamples: gyroscopes,
      now: at,
    );
  }

  ARCalibratedOrientationPipeline calibratedPipeline({
    Duration validity = const Duration(minutes: 10),
  }) {
    final lifecycle = ARGyroscopeCalibrationLifecycle(
      minimumWindows: 3,
      minimumCalibrationSpan: const Duration(seconds: 1),
      maximumWindowGap: const Duration(seconds: 1),
      calibrationValidity: validity,
    );
    final pipeline = ARCalibratedOrientationPipeline(
      estimator: ARDeviceOrientationEstimator(tiltCorrectionGain: 0),
      calibrationLifecycle: lifecycle,
    );
    for (var i = 0; i < 3; i++) {
      final at = start.add(Duration(milliseconds: i * 500));
      final result = pipeline.observeStationaryWindow(
        stationaryWindow(at, 1000000000 + i * 500000000),
        now: at,
      );
      if (i == 2) {
        expect(result.phase, ARGyroscopeCalibrationPhase.calibrated);
      }
    }
    return pipeline;
  }

  test('applies calibrated vector bias before gyro integration', () {
    final pipeline = calibratedPipeline();
    final initialized = pipeline.update(
      accelerometer: accel(start.add(const Duration(seconds: 2)), 3000000000),
      gyroscope: gyro(start.add(const Duration(seconds: 2)), 3000000000),
      now: start.add(const Duration(seconds: 2)),
    );
    expect(initialized.gyroBiasCompensationApplied, isFalse);
    expect(initialized.gyroCalibrationPhase, ARGyroscopeCalibrationPhase.calibrated);

    final updatedAt = start.add(const Duration(milliseconds: 2100));
    final updated = pipeline.update(
      accelerometer: accel(updatedAt, 3100000000),
      gyroscope: gyro(updatedAt, 3100000000),
      now: updatedAt,
    );
    expect(updated.gyroBiasCompensationApplied, isTrue);
    expect(updated.deviceToWorld.angle, closeTo(0.01, 1e-6));
  });

  test('uncalibrated pipeline keeps raw gyro integration explicit', () {
    final pipeline = ARCalibratedOrientationPipeline(
      estimator: ARDeviceOrientationEstimator(tiltCorrectionGain: 0),
    );
    pipeline.update(
      accelerometer: accel(start, 1000000000),
      gyroscope: gyro(start, 1000000000),
      now: start,
    );
    final at = start.add(const Duration(milliseconds: 100));
    final result = pipeline.update(
      accelerometer: accel(at, 1100000000),
      gyroscope: gyro(at, 1100000000),
      now: at,
    );
    expect(result.gyroBiasCompensationApplied, isFalse);
    expect(result.gyroCalibrationPhase, ARGyroscopeCalibrationPhase.uncalibrated);
    expect(result.deviceToWorld.angle, closeTo(0.012, 1e-6));
  });

  test('expired calibration is not applied even when previously calibrated', () {
    final pipeline = calibratedPipeline(validity: const Duration(seconds: 1));
    final at = start.add(const Duration(seconds: 3));
    pipeline.update(
      accelerometer: accel(at, 3000000000),
      gyroscope: gyro(at, 3000000000),
      now: at,
    );
    final nextAt = at.add(const Duration(milliseconds: 100));
    final result = pipeline.update(
      accelerometer: accel(nextAt, 3100000000),
      gyroscope: gyro(nextAt, 3100000000),
      now: nextAt,
    );
    expect(result.gyroBiasCompensationApplied, isFalse);
    expect(result.gyroCalibrationPhase, ARGyroscopeCalibrationPhase.expired);
    expect(result.gyroCalibrationReason, ARGyroscopeCalibrationReason.calibrationExpired);
  });

  test('interrupt clears calibration and estimator integration state', () {
    final pipeline = calibratedPipeline();
    final interrupted = pipeline.interrupt();
    expect(interrupted.phase, ARGyroscopeCalibrationPhase.degraded);
    expect(interrupted.reason, ARGyroscopeCalibrationReason.interrupted);
    expect(pipeline.estimator.phase, ARDeviceOrientationPhase.uninitialized);

    final at = start.add(const Duration(seconds: 2));
    final result = pipeline.update(
      accelerometer: accel(at, 3000000000),
      gyroscope: gyro(at, 3000000000),
      now: at,
    );
    expect(result.gyroBiasCompensationApplied, isFalse);
    expect(result.gyroCalibrationPhase, ARGyroscopeCalibrationPhase.degraded);
  });

  test('reset explicitly clears both orientation and calibration', () {
    final pipeline = calibratedPipeline();
    final reset = pipeline.reset();
    expect(reset.phase, ARGyroscopeCalibrationPhase.uncalibrated);
    expect(pipeline.estimator.phase, ARDeviceOrientationPhase.uninitialized);
  });
}
