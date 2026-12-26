import 'ar_device_orientation_estimator.dart';
import 'ar_gyroscope_calibration_lifecycle.dart';
import 'ar_magnetic_disturbance_assessment.dart';
import 'ar_sensor_fusion_input.dart';
import 'geospatial/ar_sensor_fusion.dart';

/// Describes what the current orientation evidence actually supports.
enum AROrientationQualityState { unavailable, degraded, tiltOnly }

/// Yaw remains unobservable until a separately validated heading is fused.
enum AROrientationYawState { unobservable, headingEvidenceAvailable }

enum AROrientationQualityReason {
  estimatorUninitialized,
  estimatorDegraded,
  estimatorFresh,
  estimatorStale,
  estimatorFromFuture,
  sensorFusionInputRejected,
  headingReferenceUnknown,
  headingStale,
  headingFromFuture,
  headingUncertaintyMissing,
  magneticDisturbanceUnknown,
  magneticDisturbanceStale,
  magneticDisturbanceFromFuture,
  magneticDisturbanceDetected,
  magneticHeadingEvidenceAvailable,
  referencedHeadingEvidenceAvailable,
}

/// Conservative quality summary; it does not assign a numeric confidence.
class AROrientationQualityAssessment {
  const AROrientationQualityAssessment._({
    required this.state,
    required this.yawState,
    required this.reason,
    required this.observedAt,
    required this.headingReason,
    required this.tiltAvailable,
    required this.gyroCalibrationUsable,
    required this.headingReference,
    required this.headingUncertaintyDegrees,
  });

  final AROrientationQualityState state;
  final AROrientationYawState yawState;
  final AROrientationQualityReason reason;
  final DateTime observedAt;
  final AROrientationQualityReason? headingReason;
  final bool tiltAvailable;

  /// Diagnostic only: S11 does not yet subtract this bias from gyro samples.
  final bool gyroCalibrationUsable;
  final ARHeadingReference? headingReference;
  final double? headingUncertaintyDegrees;

  bool get supportsTiltOnlyOperations =>
      state == AROrientationQualityState.tiltOnly && tiltAvailable;

  /// A heading observation is evidence, not a fused yaw estimate.
  bool get hasHeadingEvidence =>
      yawState == AROrientationYawState.headingEvidenceAvailable;

  /// Assess one estimator snapshot and optional independent evidence.
  ///
  /// No state is retained. Freshness is checked at read time. The estimator's
  /// arbitrary gravity-aligned yaw is never promoted to a compass reference.
  static AROrientationQualityAssessment assess({
    required ARDeviceOrientationEstimate estimate,
    required DateTime now,
    Duration maxEstimateAge = const Duration(milliseconds: 250),
    ARSensorFusionInputAssessment? sensorInput,
    ARGyroscopeCalibrationSnapshot? gyroCalibration,
    ARHeadingObservation? heading,
    ARMagneticDisturbanceAssessment? magneticDisturbance,
    Duration maxHeadingAge = const Duration(milliseconds: 500),
  }) {
    if (maxEstimateAge < Duration.zero || maxHeadingAge < Duration.zero) {
      throw ArgumentError('Orientation quality age limits must not be negative.');
    }
    final instant = now.toUtc();
    final observedAt = estimate.observedAt.toUtc();
    final age = instant.difference(observedAt);
    final calibrationUsable = gyroCalibration?.isUsable == true &&
        gyroCalibration!.expiresAt != null &&
        !instant.isAfter(gyroCalibration.expiresAt!);

    AROrientationQualityState state;
    AROrientationQualityReason reason;
    final initialized = estimate.phase != ARDeviceOrientationPhase.uninitialized;
    if (!initialized) {
      state = AROrientationQualityState.unavailable;
      reason = AROrientationQualityReason.estimatorUninitialized;
    } else if (age.isNegative) {
      state = AROrientationQualityState.degraded;
      reason = AROrientationQualityReason.estimatorFromFuture;
    } else if (age > maxEstimateAge) {
      state = AROrientationQualityState.degraded;
      reason = AROrientationQualityReason.estimatorStale;
    } else if (estimate.phase == ARDeviceOrientationPhase.degraded) {
      state = AROrientationQualityState.degraded;
      reason = AROrientationQualityReason.estimatorDegraded;
    } else if (sensorInput != null && !sensorInput.isUsable) {
      state = AROrientationQualityState.degraded;
      reason = AROrientationQualityReason.sensorFusionInputRejected;
    } else {
      state = AROrientationQualityState.tiltOnly;
      reason = AROrientationQualityReason.estimatorFresh;
    }

    var yawState = AROrientationYawState.unobservable;
    AROrientationQualityReason? headingReason;
    ARHeadingReference? headingReference;
    double? headingUncertainty;
    if (heading != null) {
      headingReference = heading.reference;
      headingUncertainty = heading.uncertaintyDegrees;
      final headingAge = instant.difference(heading.observedAt.toUtc());
      if (headingAge.isNegative) {
        headingReason = AROrientationQualityReason.headingFromFuture;
      } else if (headingAge > maxHeadingAge) {
        headingReason = AROrientationQualityReason.headingStale;
      } else if (heading.reference == ARHeadingReference.unknown) {
        headingReason = AROrientationQualityReason.headingReferenceUnknown;
      } else if (heading.uncertaintyDegrees == null) {
        headingReason = AROrientationQualityReason.headingUncertaintyMissing;
      } else if (heading.reference == ARHeadingReference.magneticNorth &&
          magneticDisturbance == null) {
        headingReason = AROrientationQualityReason.magneticDisturbanceUnknown;
      } else if (heading.reference == ARHeadingReference.magneticNorth &&
          instant.difference(magneticDisturbance!.assessedAt).isNegative) {
        headingReason = AROrientationQualityReason.magneticDisturbanceFromFuture;
      } else if (heading.reference == ARHeadingReference.magneticNorth &&
          instant.difference(magneticDisturbance!.assessedAt) > maxHeadingAge) {
        headingReason = AROrientationQualityReason.magneticDisturbanceStale;
      } else if (heading.reference == ARHeadingReference.magneticNorth &&
          magneticDisturbance!.state == ARMagneticDisturbanceState.disturbed) {
        headingReason = AROrientationQualityReason.magneticDisturbanceDetected;
      } else if (heading.reference == ARHeadingReference.magneticNorth &&
          magneticDisturbance!.state != ARMagneticDisturbanceState.nominal) {
        headingReason = AROrientationQualityReason.magneticDisturbanceUnknown;
      } else {
        yawState = AROrientationYawState.headingEvidenceAvailable;
        headingReason = heading.reference == ARHeadingReference.magneticNorth
            ? AROrientationQualityReason.magneticHeadingEvidenceAvailable
            : AROrientationQualityReason.referencedHeadingEvidenceAvailable;
      }
    }

    return AROrientationQualityAssessment._(
      state: state,
      yawState: yawState,
      reason: reason,
      observedAt: observedAt,
      headingReason: headingReason,
      tiltAvailable: state == AROrientationQualityState.tiltOnly,
      gyroCalibrationUsable: calibrationUsable,
      headingReference: headingReference,
      headingUncertaintyDegrees: headingUncertainty,
    );
  }
}
