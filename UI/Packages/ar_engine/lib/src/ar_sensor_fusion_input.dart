import 'ar_sensor_observation.dart';

enum ARSensorFusionInputReason {
  accepted, missingSensor, duplicateSensor, invalidUnit, nonFiniteValues,
  futureObservation, staleObservation, excessiveWallClockSkew,
  missingNativeTimestamp, invalidNativeTimestamp, excessiveNativeTimestampSkew,
  unreliableMagnetometer, lowMagnetometerAccuracy, unknownMagnetometerAccuracy,
}

/// A validated, synchronized sample window. This is an input gate, not a
/// fusion algorithm: it does not calculate orientation, heading, north
/// reference, calibration, or spatial confidence.
class ARSensorFusionInputAssessment {
  const ARSensorFusionInputAssessment._({
    required this.reason,
    this.observations = const <ARSensorObservation>[],
    this.wallClockSkew,
    this.nativeTimestampSkew,
  });

  final ARSensorFusionInputReason reason;
  final List<ARSensorObservation> observations;
  final Duration? wallClockSkew;
  final Duration? nativeTimestampSkew;
  bool get isUsable => reason == ARSensorFusionInputReason.accepted;

  /// Requires one fresh sample of each sensor, correct units, bounded
  /// wall-clock and native monotonic skew, and medium/high magnetometer
  /// accuracy. Missing native timestamps and unknown magnetic accuracy fail
  /// closed by default.
  static ARSensorFusionInputAssessment assess(
    List<ARSensorObservation> samples, {
    required DateTime now,
    Duration maxAge = const Duration(milliseconds: 500),
    Duration maxWallClockSkew = const Duration(milliseconds: 100),
    Duration maxNativeTimestampSkew = const Duration(milliseconds: 100),
    bool requireNativeTimestamps = true,
  }) {
    if (maxAge < Duration.zero ||
        maxWallClockSkew < Duration.zero ||
        maxNativeTimestampSkew < Duration.zero) {
      throw ArgumentError('Sensor fusion input limits must not be negative.');
    }

    final byKind = <ARSensorObservationKind, ARSensorObservation>{};
    for (final sample in samples) {
      if (byKind.containsKey(sample.kind)) {
        return _reject(ARSensorFusionInputReason.duplicateSensor);
      }
      byKind[sample.kind] = sample;
    }
    final kinds = ARSensorObservationKind.values;
    if (kinds.any((kind) => !byKind.containsKey(kind))) {
      return _reject(ARSensorFusionInputReason.missingSensor);
    }
    final ordered = kinds.map((kind) => byKind[kind]!).toList();

    for (final sample in ordered) {
      final expectedUnit = switch (sample.kind) {
        ARSensorObservationKind.accelerometer =>
          ARSensorObservationUnit.metresPerSecondSquared,
        ARSensorObservationKind.gyroscope =>
          ARSensorObservationUnit.radiansPerSecond,
        ARSensorObservationKind.magnetometer =>
          ARSensorObservationUnit.microtesla,
      };
      if (sample.unit != expectedUnit) {
        return _reject(ARSensorFusionInputReason.invalidUnit);
      }
      if (!sample.hasFiniteValues) {
        return _reject(ARSensorFusionInputReason.nonFiniteValues);
      }
    }

    final instant = now.toUtc();
    for (final sample in ordered) {
      final age = instant.difference(sample.observedAt.toUtc());
      if (age.isNegative) return _reject(ARSensorFusionInputReason.futureObservation);
      if (age > maxAge) return _reject(ARSensorFusionInputReason.staleObservation);
    }

    final wallTimes = ordered.map((s) => s.observedAt.toUtc()).toList()..sort();
    final wallSkew = wallTimes.last.difference(wallTimes.first);
    if (wallSkew > maxWallClockSkew) {
      return _reject(
        ARSensorFusionInputReason.excessiveWallClockSkew,
        wallClockSkew: wallSkew,
      );
    }

    final nativeTimes = ordered.map((s) => s.sourceTimestampNanos).toList();
    if (nativeTimes.whereType<int>().any((timestamp) => timestamp < 0)) {
      return _reject(ARSensorFusionInputReason.invalidNativeTimestamp);
    }
    Duration? nativeSkew;
    if (nativeTimes.any((timestamp) => timestamp == null)) {
      if (requireNativeTimestamps) {
        return _reject(ARSensorFusionInputReason.missingNativeTimestamp);
      }
    } else {
      final timestamps = nativeTimes.cast<int>();
      final sorted = timestamps.toList()..sort();
      nativeSkew = Duration(
        microseconds: ((sorted.last - sorted.first) / 1000).ceil(),
      );
      if (nativeSkew > maxNativeTimestampSkew) {
        return _reject(
          ARSensorFusionInputReason.excessiveNativeTimestampSkew,
          wallClockSkew: wallSkew,
          nativeTimestampSkew: nativeSkew,
        );
      }
    }

    switch (byKind[ARSensorObservationKind.magnetometer]!.accuracy) {
      case ARSensorObservationAccuracy.unreliable:
        return _reject(ARSensorFusionInputReason.unreliableMagnetometer);
      case ARSensorObservationAccuracy.low:
        return _reject(ARSensorFusionInputReason.lowMagnetometerAccuracy);
      case ARSensorObservationAccuracy.unknown:
        return _reject(ARSensorFusionInputReason.unknownMagnetometerAccuracy);
      case ARSensorObservationAccuracy.medium:
      case ARSensorObservationAccuracy.high:
        break;
    }

    return ARSensorFusionInputAssessment._(
      reason: ARSensorFusionInputReason.accepted,
      observations: List<ARSensorObservation>.unmodifiable(ordered),
      wallClockSkew: wallSkew,
      nativeTimestampSkew: nativeSkew,
    );
  }

  static ARSensorFusionInputAssessment _reject(
    ARSensorFusionInputReason reason, {
    Duration? wallClockSkew,
    Duration? nativeTimestampSkew,
  }) =>
      ARSensorFusionInputAssessment._(
        reason: reason,
        wallClockSkew: wallClockSkew,
        nativeTimestampSkew: nativeTimestampSkew,
      );
}
