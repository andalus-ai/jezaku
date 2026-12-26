import 'dart:math' as math;

import 'ar_sensor_observation.dart';

/// Outcome of a bounded magnetic-field magnitude stability assessment.
enum ARMagneticDisturbanceState { unknown, nominal, disturbed }

enum ARMagneticDisturbanceReason {
  assessed,
  insufficientSamples,
  invalidUnit,
  nonFiniteValues,
  futureObservation,
  staleObservation,
  unreliableAccuracy,
  lowAccuracy,
  unknownAccuracy,
  fieldMagnitudeOutOfRange,
  unstableMagnitude,
}

/// A conservative assessment of magnetometer magnitude over a short window.
///
/// This detects only magnitude anomalies and temporal instability. It does
/// not estimate heading, inclination, north reference, sensor calibration,
/// hard/soft-iron parameters, or spatial confidence. Thresholds are caller
/// policy and must be validated for the target device and environment.
class ARMagneticDisturbanceAssessment {
  const ARMagneticDisturbanceAssessment._({
    required this.state,
    required this.reason,
    required this.sampleCount,
    required this.assessedAt,
    this.medianMagnitudeMicrotesla,
    this.maximumDeviationMicrotesla,
  });

  final ARMagneticDisturbanceState state;
  final ARMagneticDisturbanceReason reason;
  final int sampleCount;
  final DateTime assessedAt;

  /// Median vector magnitude in µT, when a complete window was measurable.
  final double? medianMagnitudeMicrotesla;

  /// Largest absolute deviation from the window median, in µT.
  final double? maximumDeviationMicrotesla;

  bool get isUsable => state == ARMagneticDisturbanceState.nominal;

  /// Assess a short set of magnetometer observations.
  ///
  /// Defaults are intentionally broad screening limits, not a geomagnetic
  /// reference model. Tune them only from documented device/environment
  /// measurements. The input is never retained.
  static ARMagneticDisturbanceAssessment assess(
    List<ARSensorObservation> samples, {
    required DateTime now,
    int minimumSamples = 5,
    Duration maxAge = const Duration(milliseconds: 500),
    double minimumFieldMagnitudeMicrotesla = 15,
    double maximumFieldMagnitudeMicrotesla = 90,
    double maximumDeviationMicrotesla = 8,
    double maximumRelativeDeviation = 0.25,
  }) {
    if (minimumSamples < 3 ||
        maxAge < Duration.zero ||
        !minimumFieldMagnitudeMicrotesla.isFinite ||
        !maximumFieldMagnitudeMicrotesla.isFinite ||
        !maximumDeviationMicrotesla.isFinite ||
        !maximumRelativeDeviation.isFinite ||
        minimumFieldMagnitudeMicrotesla <= 0 ||
        maximumFieldMagnitudeMicrotesla <= minimumFieldMagnitudeMicrotesla ||
        maximumDeviationMicrotesla < 0 ||
        maximumRelativeDeviation < 0) {
      throw ArgumentError('Invalid magnetic disturbance assessment limits.');
    }
    final instant = now.toUtc();
    if (samples.length < minimumSamples) {
      return _unknown(
        ARMagneticDisturbanceReason.insufficientSamples,
        samples.length,
        instant,
      );
    }

    final magnitudes = <double>[];
    for (final sample in samples) {
      if (sample.kind != ARSensorObservationKind.magnetometer ||
          sample.unit != ARSensorObservationUnit.microtesla) {
        return _unknown(ARMagneticDisturbanceReason.invalidUnit, samples.length, instant);
      }
      if (!sample.hasFiniteValues) {
        return _unknown(
          ARMagneticDisturbanceReason.nonFiniteValues,
          samples.length,
          instant,
        );
      }
      final age = instant.difference(sample.observedAt.toUtc());
      if (age.isNegative) {
        return _unknown(
          ARMagneticDisturbanceReason.futureObservation,
          samples.length,
          instant,
        );
      }
      if (age > maxAge) {
        return _unknown(
          ARMagneticDisturbanceReason.staleObservation,
          samples.length,
          instant,
        );
      }
      switch (sample.accuracy) {
        case ARSensorObservationAccuracy.unreliable:
          return _unknown(
            ARMagneticDisturbanceReason.unreliableAccuracy,
            samples.length,
            instant,
          );
        case ARSensorObservationAccuracy.low:
          return _unknown(
            ARMagneticDisturbanceReason.lowAccuracy,
            samples.length,
            instant,
          );
        case ARSensorObservationAccuracy.unknown:
          return _unknown(
            ARMagneticDisturbanceReason.unknownAccuracy,
            samples.length,
            instant,
          );
        case ARSensorObservationAccuracy.medium:
        case ARSensorObservationAccuracy.high:
          break;
      }
      magnitudes.add(math.sqrt(
        sample.x * sample.x + sample.y * sample.y + sample.z * sample.z,
      ));
    }

    final sorted = magnitudes.toList()..sort();
    final middle = sorted.length ~/ 2;
    final median = sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2;
    final deviation = magnitudes
        .map((value) => (value - median).abs())
        .reduce((a, b) => a > b ? a : b);
    final relativeDeviation = deviation / median;

    if (median < minimumFieldMagnitudeMicrotesla ||
        median > maximumFieldMagnitudeMicrotesla) {
      return _measured(
        ARMagneticDisturbanceState.disturbed,
        ARMagneticDisturbanceReason.fieldMagnitudeOutOfRange,
        magnitudes.length,
        median,
        deviation,
        instant,
      );
    }
    if (deviation > maximumDeviationMicrotesla ||
        relativeDeviation > maximumRelativeDeviation) {
      return _measured(
        ARMagneticDisturbanceState.disturbed,
        ARMagneticDisturbanceReason.unstableMagnitude,
        magnitudes.length,
        median,
        deviation,
        instant,
      );
    }
    return _measured(
      ARMagneticDisturbanceState.nominal,
      ARMagneticDisturbanceReason.assessed,
      magnitudes.length,
      median,
      deviation,
      instant,
    );
  }

  static ARMagneticDisturbanceAssessment _unknown(
    ARMagneticDisturbanceReason reason,
    int count,
    DateTime assessedAt,
  ) =>
      ARMagneticDisturbanceAssessment._(
        state: ARMagneticDisturbanceState.unknown,
        reason: reason,
        sampleCount: count,
        assessedAt: assessedAt,
      );

  static ARMagneticDisturbanceAssessment _measured(
    ARMagneticDisturbanceState state,
    ARMagneticDisturbanceReason reason,
    int count,
    double median,
    double deviation,
    DateTime assessedAt,
  ) =>
      ARMagneticDisturbanceAssessment._(
        state: state,
        reason: reason,
        sampleCount: count,
        assessedAt: assessedAt,
        medianMagnitudeMicrotesla: median,
        maximumDeviationMicrotesla: deviation,
      );
}
