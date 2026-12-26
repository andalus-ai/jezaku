import 'dart:math' as math;

import 'ar_sensor_observation.dart';
import 'models/ar_vector3.dart';

/// Conservative classification of a paired accelerometer/gyroscope window.
enum ARStationaryState { unknown, stationary, moving }

enum ARStationaryReason {
  assessedStationary,
  assessedMoving,
  insufficientSamples,
  sampleCountMismatch,
  invalidSensorKind,
  invalidUnit,
  nonFiniteValues,
  futureObservation,
  staleObservation,
  missingNativeTimestamp,
  invalidNativeTimestamp,
  timestampRegression,
  excessiveSensorSkew,
  excessiveWallClockSkew,
  accelerationMagnitudeOutsideGravity,
  accelerationMagnitudeUnstable,
  gyroRateAboveThreshold,
  gyroRateUnstable,
}

/// A short-window stationarity result and a candidate gyroscope zero-rate bias.
///
/// [gyroBiasRadiansPerSecond] is the mean gyro vector for this window and is
/// populated only when every configured stationarity test passes. It is a
/// candidate estimate, not a persistent calibration and is never applied to
/// sensor data by this class.
class ARStationaryAssessment {
  const ARStationaryAssessment._({
    required this.state,
    required this.reason,
    required this.sampleCount,
    this.meanAccelerationMagnitude,
    this.accelerationMagnitudeStdDev,
    this.meanGyroRateRadiansPerSecond,
    this.gyroRateStdDevRadiansPerSecond,
    this.gyroBiasRadiansPerSecond,
    this.observedAt,
  });

  final ARStationaryState state;
  final ARStationaryReason reason;
  final int sampleCount;
  final double? meanAccelerationMagnitude;
  final double? accelerationMagnitudeStdDev;
  final double? meanGyroRateRadiansPerSecond;
  final double? gyroRateStdDevRadiansPerSecond;
  final ARVector3? gyroBiasRadiansPerSecond;
  final DateTime? observedAt;

  bool get isStationary => state == ARStationaryState.stationary;
  bool get hasBiasCandidate => isStationary && gyroBiasRadiansPerSecond != null;

  /// Assess aligned samples without retaining them.
  ///
  /// Both lists must be in acquisition order and have one-to-one paired
  /// observations. Native timestamps must share a monotonic clock. Thresholds
  /// are conservative defaults, not universal hardware calibration limits.
  static ARStationaryAssessment assess({
    required List<ARSensorObservation> accelerometerSamples,
    required List<ARSensorObservation> gyroscopeSamples,
    required DateTime now,
    int minimumSamples = 10,
    Duration maxAge = const Duration(milliseconds: 500),
    Duration maxPairSkew = const Duration(milliseconds: 20),
    Duration maxWallClockSkew = const Duration(milliseconds: 100),
    double gravity = 9.80665,
    double gravityMagnitudeTolerance = 0.8,
    double maximumAccelerationMagnitudeStdDev = 0.12,
    double maximumMeanGyroRateRadiansPerSecond = 0.035,
    double maximumGyroRateStdDevRadiansPerSecond = 0.008,
  }) {
    if (minimumSamples < 3 ||
        maxAge < Duration.zero ||
        maxPairSkew < Duration.zero ||
        maxWallClockSkew < Duration.zero ||
        !gravity.isFinite ||
        gravity <= 0 ||
        !gravityMagnitudeTolerance.isFinite ||
        gravityMagnitudeTolerance <= 0 ||
        !maximumAccelerationMagnitudeStdDev.isFinite ||
        maximumAccelerationMagnitudeStdDev < 0 ||
        !maximumMeanGyroRateRadiansPerSecond.isFinite ||
        maximumMeanGyroRateRadiansPerSecond < 0 ||
        !maximumGyroRateStdDevRadiansPerSecond.isFinite ||
        maximumGyroRateStdDevRadiansPerSecond < 0) {
      throw ArgumentError('Invalid stationary assessment limits.');
    }

    final count = accelerometerSamples.length;
    ARStationaryAssessment unknown(ARStationaryReason reason) =>
        ARStationaryAssessment._(
          state: ARStationaryState.unknown,
          reason: reason,
          sampleCount: count,
        );

    if (count < minimumSamples) {
      return unknown(ARStationaryReason.insufficientSamples);
    }
    if (gyroscopeSamples.length != count) {
      return unknown(ARStationaryReason.sampleCountMismatch);
    }

    final accelerationMagnitudes = <double>[];
    final gyroVectors = <ARVector3>[];
    final instant = now.toUtc();
    int? previousAccelTimestamp;
    int? previousGyroTimestamp;

    for (var i = 0; i < count; i++) {
      final accel = accelerometerSamples[i];
      final gyro = gyroscopeSamples[i];
      if (accel.kind != ARSensorObservationKind.accelerometer ||
          gyro.kind != ARSensorObservationKind.gyroscope) {
        return unknown(ARStationaryReason.invalidSensorKind);
      }
      if (accel.unit != ARSensorObservationUnit.metresPerSecondSquared ||
          gyro.unit != ARSensorObservationUnit.radiansPerSecond) {
        return unknown(ARStationaryReason.invalidUnit);
      }
      if (!accel.hasFiniteValues || !gyro.hasFiniteValues) {
        return unknown(ARStationaryReason.nonFiniteValues);
      }

      for (final sample in <ARSensorObservation>[accel, gyro]) {
        final age = instant.difference(sample.observedAt.toUtc());
        if (age.isNegative) return unknown(ARStationaryReason.futureObservation);
        if (age > maxAge) return unknown(ARStationaryReason.staleObservation);
      }
      if ((accel.observedAt.toUtc().difference(gyro.observedAt.toUtc())).abs() >
          maxWallClockSkew) {
        return unknown(ARStationaryReason.excessiveWallClockSkew);
      }

      final accelTime = accel.sourceTimestampNanos;
      final gyroTime = gyro.sourceTimestampNanos;
      if (accelTime == null || gyroTime == null) {
        return unknown(ARStationaryReason.missingNativeTimestamp);
      }
      if (accelTime < 0 || gyroTime < 0) {
        return unknown(ARStationaryReason.invalidNativeTimestamp);
      }
      if ((accelTime - gyroTime).abs() > maxPairSkew.inMicroseconds * 1000) {
        return unknown(ARStationaryReason.excessiveSensorSkew);
      }
      if ((previousAccelTimestamp != null && accelTime <= previousAccelTimestamp) ||
          (previousGyroTimestamp != null && gyroTime <= previousGyroTimestamp)) {
        return unknown(ARStationaryReason.timestampRegression);
      }
      previousAccelTimestamp = accelTime;
      previousGyroTimestamp = gyroTime;

      accelerationMagnitudes.add(math.sqrt(
        accel.x * accel.x + accel.y * accel.y + accel.z * accel.z,
      ));
      final vector = ARVector3(gyro.x, gyro.y, gyro.z);
      gyroVectors.add(vector);
    }

    double mean(List<double> values) =>
        values.reduce((a, b) => a + b) / values.length;
    double stdDev(List<double> values) {
      final average = mean(values);
      final variance = values
              .map((value) => (value - average) * (value - average))
              .reduce((a, b) => a + b) /
          values.length;
      return math.sqrt(variance);
    }

    final accelMean = mean(accelerationMagnitudes);
    final accelStdDev = stdDev(accelerationMagnitudes);
    final bias = ARVector3(
      mean(gyroVectors.map((v) => v.x).toList()),
      mean(gyroVectors.map((v) => v.y).toList()),
      mean(gyroVectors.map((v) => v.z).toList()),
    );
    final meanGyroRate = bias.length;
    final gyroStdDev = math.sqrt(gyroVectors
            .map((value) => (value - bias).lengthSquared)
            .reduce((a, b) => a + b) /
        gyroVectors.length);

    ARStationaryReason? failure;
    if ((accelMean - gravity).abs() > gravityMagnitudeTolerance) {
      failure = ARStationaryReason.accelerationMagnitudeOutsideGravity;
    } else if (accelStdDev > maximumAccelerationMagnitudeStdDev) {
      failure = ARStationaryReason.accelerationMagnitudeUnstable;
    } else if (meanGyroRate > maximumMeanGyroRateRadiansPerSecond) {
      failure = ARStationaryReason.gyroRateAboveThreshold;
    } else if (gyroStdDev > maximumGyroRateStdDevRadiansPerSecond) {
      failure = ARStationaryReason.gyroRateUnstable;
    }

    final stationary = failure == null;
    return ARStationaryAssessment._(
      state: stationary ? ARStationaryState.stationary : ARStationaryState.moving,
      reason: failure ?? ARStationaryReason.assessedStationary,
      sampleCount: count,
      meanAccelerationMagnitude: accelMean,
      accelerationMagnitudeStdDev: accelStdDev,
      meanGyroRateRadiansPerSecond: meanGyroRate,
      gyroRateStdDevRadiansPerSecond: gyroStdDev,
      gyroBiasRadiansPerSecond: stationary ? bias : null,
      observedAt: now.toUtc(),
    );
  }
}
