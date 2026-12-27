import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 26, 4);
  ARDeviceOrientationEstimate estimate({
    ARDeviceOrientationPhase phase = ARDeviceOrientationPhase.gyroPropagated,
    DateTime? observedAt,
  }) => ARDeviceOrientationEstimate(
        phase: phase,
        reason: ARDeviceOrientationReason.updated,
        deviceToWorld: const ARQuaternion.identity(),
        observedAt: observedAt ?? now,
        tiltCorrectionApplied: true,
      );

  ARHeadingObservation heading({
    ARHeadingReference reference = ARHeadingReference.trueNorth,
    DateTime? observedAt,
    double? uncertainty = 2,
  }) => ARHeadingObservation(
        headingDegrees: 90,
        reference: reference,
        source: 'validated-device-heading',
        observedAt: observedAt ?? now,
        uncertaintyDegrees: uncertainty,
      );

  test('fresh gravity-referenced estimate supports tilt only, never yaw', () {
    final result = AROrientationQualityAssessment.assess(
      estimate: estimate(), now: now,
    );
    expect(result.state, AROrientationQualityState.tiltOnly);
    expect(result.supportsTiltOnlyOperations, isTrue);
    expect(result.yawState, AROrientationYawState.unobservable);
    expect(result.hasHeadingEvidence, isFalse);
    expect(result.headingUncertaintyDegrees, isNull);
  });

  test('uninitialized, degraded, stale and future estimates fail closed', () {
    expect(
      AROrientationQualityAssessment.assess(
        estimate: estimate(phase: ARDeviceOrientationPhase.uninitialized),
        now: now,
      ).state,
      AROrientationQualityState.unavailable,
    );
    expect(
      AROrientationQualityAssessment.assess(
        estimate: estimate(phase: ARDeviceOrientationPhase.degraded), now: now,
      ).state,
      AROrientationQualityState.degraded,
    );
    expect(
      AROrientationQualityAssessment.assess(
        estimate: estimate(observedAt: now.subtract(const Duration(seconds: 1))),
        now: now,
      ).reason,
      AROrientationQualityReason.estimatorStale,
    );
    expect(
      AROrientationQualityAssessment.assess(
        estimate: estimate(observedAt: now.add(const Duration(seconds: 1))),
        now: now,
      ).reason,
      AROrientationQualityReason.estimatorFromFuture,
    );
  });

  test('rejected complete sensor window degrades an otherwise fresh estimate', () {
    final input = ARSensorFusionInputAssessment.assess([], now: now);
    final result = AROrientationQualityAssessment.assess(
      estimate: estimate(), now: now, sensorInput: input,
    );
    expect(result.state, AROrientationQualityState.degraded);
    expect(result.reason, AROrientationQualityReason.sensorFusionInputRejected);
  });

  test('true-north heading evidence remains separate from tilt quaternion', () {
    final result = AROrientationQualityAssessment.assess(
      estimate: estimate(), now: now, heading: heading(),
    );
    expect(result.state, AROrientationQualityState.tiltOnly);
    expect(result.hasHeadingEvidence, isTrue);
    expect(result.yawState, AROrientationYawState.headingEvidenceAvailable);
    expect(result.headingReference, ARHeadingReference.trueNorth);
    expect(result.headingUncertaintyDegrees, 2);
  });

  test('unknown, stale, future and uncertainty-free heading is not evidence', () {
    final cases = <(ARHeadingObservation, AROrientationQualityReason)>[
      (heading(reference: ARHeadingReference.unknown),
        AROrientationQualityReason.headingReferenceUnknown),
      (heading(observedAt: now.subtract(const Duration(seconds: 1))),
        AROrientationQualityReason.headingStale),
      (heading(observedAt: now.add(const Duration(seconds: 1))),
        AROrientationQualityReason.headingFromFuture),
      (heading(uncertainty: null),
        AROrientationQualityReason.headingUncertaintyMissing),
    ];
    for (final item in cases) {
      final result = AROrientationQualityAssessment.assess(
        estimate: estimate(), now: now, heading: item.$1,
      );
      expect(result.hasHeadingEvidence, isFalse);
      expect(result.headingReason, item.$2);
    }
  });

  test('magnetic heading requires nominal disturbance screening', () {
    final magnetic = heading(reference: ARHeadingReference.magneticNorth);
    final disturbed = ARMagneticDisturbanceAssessment.assess(
      List.generate(5, (i) => ARSensorObservation(
        kind: ARSensorObservationKind.magnetometer,
        observedAt: now,
        x: 100, y: 0, z: 0,
        unit: ARSensorObservationUnit.microtesla,
        accuracy: ARSensorObservationAccuracy.high,
        sourceTimestampNanos: 1000000000 + i * 10000000,
      )),
      now: now,
    );
    expect(disturbed.state, ARMagneticDisturbanceState.disturbed);
    final unknown = AROrientationQualityAssessment.assess(
      estimate: estimate(), now: now, heading: magnetic,
    );
    expect(unknown.hasHeadingEvidence, isFalse);
    expect(unknown.headingReason, AROrientationQualityReason.magneticDisturbanceUnknown);

    final nominal = ARMagneticDisturbanceAssessment.assess(
      List.generate(5, (i) => ARSensorObservation(
        kind: ARSensorObservationKind.magnetometer,
        observedAt: now,
        x: 30, y: 0, z: 0,
        unit: ARSensorObservationUnit.microtesla,
        accuracy: ARSensorObservationAccuracy.high,
        sourceTimestampNanos: 1000000000 + i * 10000000,
      )),
      now: now,
    );
    expect(nominal.state, ARMagneticDisturbanceState.nominal);
    final accepted = AROrientationQualityAssessment.assess(
      estimate: estimate(), now: now, heading: magnetic,
      magneticDisturbance: nominal,
    );
    expect(accepted.hasHeadingEvidence, isTrue);

    final staleScreen = ARMagneticDisturbanceAssessment.assess(
      List.generate(5, (i) => ARSensorObservation(
        kind: ARSensorObservationKind.magnetometer,
        observedAt: now.subtract(const Duration(seconds: 2)),
        x: 30, y: 0, z: 0,
        unit: ARSensorObservationUnit.microtesla,
        accuracy: ARSensorObservationAccuracy.high,
        sourceTimestampNanos: 1000000000 + i * 10000000,
      )),
      now: now.subtract(const Duration(seconds: 2)),
    );
    final staleResult = AROrientationQualityAssessment.assess(
      estimate: estimate(), now: now, heading: magnetic,
      magneticDisturbance: staleScreen,
    );
    expect(staleResult.hasHeadingEvidence, isFalse);
    expect(staleResult.headingReason, AROrientationQualityReason.magneticDisturbanceStale);

    final rejected = AROrientationQualityAssessment.assess(
      estimate: estimate(), now: now, heading: magnetic,
      magneticDisturbance: disturbed,
    );
    expect(rejected.hasHeadingEvidence, isFalse);
    expect(rejected.headingReason, AROrientationQualityReason.magneticDisturbanceDetected);
  });

  test('calibration is diagnostic only and expiry is checked at assessment time', () {
    final calibrated = ARGyroscopeCalibrationSnapshot(
      phase: ARGyroscopeCalibrationPhase.calibrated,
      reason: ARGyroscopeCalibrationReason.calibrated,
      windowCount: 5,
      calibratedBiasRadiansPerSecond: const ARVector3.zero(),
      expiresAt: now.add(const Duration(minutes: 1)),
    );
    final usable = AROrientationQualityAssessment.assess(
      estimate: estimate(), now: now, gyroCalibration: calibrated,
    );
    expect(usable.gyroCalibrationUsable, isTrue);
    expect(usable.state, AROrientationQualityState.tiltOnly);

    // The estimate must be fresh at the later assessment time too, otherwise it
    // is the stale estimate, not the expired calibration, that sets the state.
    final later = now.add(const Duration(minutes: 2));
    final expired = AROrientationQualityAssessment.assess(
      estimate: estimate(observedAt: later), now: later,
      gyroCalibration: calibrated,
    );
    expect(expired.gyroCalibrationUsable, isFalse);
    expect(expired.state, AROrientationQualityState.tiltOnly);

    final absent = AROrientationQualityAssessment.assess(
      estimate: estimate(), now: now,
    );
    expect(absent.gyroCalibrationUsable, isFalse);
  });
}
