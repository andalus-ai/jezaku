import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = DateTime.utc(2026, 12, 26, 5);

  ARStationaryAssessment assessmentAt(
    DateTime time, {
    double biasX = 0.004,
    double biasY = -0.002,
    double biasZ = 0.001,
  }) =>
      ARStationaryAssessment.assess(
        accelerometerSamples: List.generate(
          12,
          (i) => ARSensorObservation(
            kind: ARSensorObservationKind.accelerometer,
            observedAt: time,
            x: 0,
            y: 9.80665,
            z: 0,
            unit: ARSensorObservationUnit.metresPerSecondSquared,
            sourceTimestampNanos: 1000000000 + i * 20000000,
          ),
        ),
        gyroscopeSamples: List.generate(
          12,
          (i) => ARSensorObservation(
            kind: ARSensorObservationKind.gyroscope,
            observedAt: time,
            x: biasX,
            y: biasY,
            z: biasZ,
            unit: ARSensorObservationUnit.radiansPerSecond,
            sourceTimestampNanos: 1000000000 + i * 20000000,
          ),
        ),
        now: time,
      );

  // Candidate biases must stay under the stationary-window rate limit
  // (0.035 rad/s), otherwise the window is rejected before the lifecycle
  // compares it with the others.
  ARGyroscopeCalibrationLifecycle lifecycle() =>
      ARGyroscopeCalibrationLifecycle(
        minimumWindows: 3,
        minimumCalibrationSpan: const Duration(seconds: 2),
        maximumWindowGap: const Duration(seconds: 2),
        calibrationValidity: const Duration(seconds: 10),
      );

  group('ARGyroscopeCalibrationLifecycle', () {
    test('requires both enough windows and minimum elapsed span', () {
      final manager = lifecycle();
      expect(
        manager.observe(assessmentAt(base), now: base).phase,
        ARGyroscopeCalibrationPhase.calibrating,
      );
      expect(
        manager
            .observe(assessmentAt(base.add(const Duration(seconds: 1))),
                now: base.add(const Duration(seconds: 1)))
            .phase,
        ARGyroscopeCalibrationPhase.calibrating,
      );
      final result = manager.observe(
        assessmentAt(base.add(const Duration(seconds: 2))),
        now: base.add(const Duration(seconds: 2)),
      );
      expect(result.phase, ARGyroscopeCalibrationPhase.calibrated);
      expect(result.isUsable, isTrue);
      expect(result.calibratedBiasRadiansPerSecond!.x, closeTo(0.004, 1e-9));
    });

    test('rejects inconsistent bias candidates and clears evidence', () {
      final manager = lifecycle();
      manager.observe(assessmentAt(base), now: base);
      final result = manager.observe(
        assessmentAt(base.add(const Duration(seconds: 1)), biasX: 0.03),
        now: base.add(const Duration(seconds: 1)),
      );
      expect(result.phase, ARGyroscopeCalibrationPhase.degraded);
      expect(result.reason, ARGyroscopeCalibrationReason.biasInconsistent);
      expect(result.windowCount, 0);
      expect(result.calibratedBiasRadiansPerSecond, isNull);
    });

    test('rejects time regression and excessive inter-window gaps', () {
      final regressing = lifecycle();
      regressing.observe(assessmentAt(base), now: base);
      expect(
        regressing.observe(assessmentAt(base), now: base).reason,
        ARGyroscopeCalibrationReason.windowTimeRegression,
      );

      final gap = lifecycle();
      gap.observe(assessmentAt(base), now: base);
      expect(
        gap
            .observe(assessmentAt(base.add(const Duration(seconds: 3))),
                now: base.add(const Duration(seconds: 3)))
            .reason,
        ARGyroscopeCalibrationReason.windowGapExceeded,
      );
    });

    test('expires calibration and requires fresh evidence', () {
      final manager = lifecycle();
      for (var i = 0; i < 3; i++) {
        final time = base.add(Duration(seconds: i));
        manager.observe(assessmentAt(time), now: time);
      }
      final expiredAt = base.add(const Duration(seconds: 13));
      final expired = manager.snapshotAt(expiredAt);
      expect(expired.phase, ARGyroscopeCalibrationPhase.expired);
      expect(expired.isUsable, isFalse);
      final result = manager.observe(
        assessmentAt(expiredAt),
        now: expiredAt,
      );
      expect(result.phase, ARGyroscopeCalibrationPhase.calibrating);
      expect(result.reason, ARGyroscopeCalibrationReason.collectingStableWindows);
      expect(result.windowCount, 1);
      expect(result.calibratedBiasRadiansPerSecond, isNull);
    });

    test('rejects stale stationary evidence before accumulation', () {
      final manager = lifecycle();
      final old = base.subtract(const Duration(seconds: 1));
      final result = manager.observe(assessmentAt(old), now: base);
      expect(result.phase, ARGyroscopeCalibrationPhase.degraded);
      expect(result.reason, ARGyroscopeCalibrationReason.stationaryWindowRejected);
      expect(result.windowCount, 0);
    });

    test('invalidates calibration on drift, rejected window and interruption', () {
      final drift = lifecycle();
      for (var i = 0; i < 3; i++) {
        final time = base.add(Duration(seconds: i));
        drift.observe(assessmentAt(time), now: time);
      }
      final driftAt = base.add(const Duration(seconds: 3));
      expect(
        drift
            .observe(assessmentAt(driftAt, biasX: 0.03), now: driftAt)
            .reason,
        ARGyroscopeCalibrationReason.calibrationDriftDetected,
      );

      final interrupted = lifecycle();
      for (var i = 0; i < 3; i++) {
        final time = base.add(Duration(seconds: i));
        interrupted.observe(assessmentAt(time), now: time);
      }
      expect(interrupted.interrupt().phase, ARGyroscopeCalibrationPhase.degraded);
      expect(interrupted.snapshot.isUsable, isFalse);
    });

    test('rejected moving window never yields a calibrated bias', () {
      final manager = lifecycle();
      final moving = ARStationaryAssessment.assess(
        accelerometerSamples: List.generate(
          12,
          (i) => ARSensorObservation(
            kind: ARSensorObservationKind.accelerometer,
            observedAt: base,
            x: 0, y: 9.80665, z: 0,
            unit: ARSensorObservationUnit.metresPerSecondSquared,
            sourceTimestampNanos: 1000000000 + i * 20000000,
          ),
        ),
        gyroscopeSamples: List.generate(
          12,
          (i) => ARSensorObservation(
            kind: ARSensorObservationKind.gyroscope,
            observedAt: base,
            x: 0.2, y: 0, z: 0,
            unit: ARSensorObservationUnit.radiansPerSecond,
            sourceTimestampNanos: 1000000000 + i * 20000000,
          ),
        ),
        now: base,
      );
      final result = manager.observe(moving, now: base);
      expect(result.phase, ARGyroscopeCalibrationPhase.degraded);
      expect(result.calibratedBiasRadiansPerSecond, isNull);
    });
  });
}
