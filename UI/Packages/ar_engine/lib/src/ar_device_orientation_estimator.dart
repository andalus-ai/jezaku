import 'ar_sensor_observation.dart';
import 'ar_gyroscope_calibration_lifecycle.dart';
import 'models/ar_quaternion.dart';
import 'models/ar_vector3.dart';

enum ARDeviceOrientationPhase { uninitialized, gravityReferenced, gyroPropagated, degraded }

enum ARDeviceOrientationReason {
  initialized,
  updated,
  invalidSensorPair,
  invalidUnit,
  nonFiniteValues,
  staleObservation,
  futureObservation,
  missingNativeTimestamp,
  invalidNativeTimestamp,
  timestampRegression,
  excessiveSensorSkew,
  excessiveIntegrationInterval,
  accelerationNotGravityLike,
}

/// Provider-neutral tilt/orientation estimate from accelerometer + gyroscope.
///
/// Quaternion maps device-local vectors into an arbitrary gravity-aligned
/// world frame. Yaw is unobservable and intentionally unreferenced: this is
/// not compass heading, true north, geospatial orientation, or pose.
class ARDeviceOrientationEstimate {
  const ARDeviceOrientationEstimate({
    required this.phase,
    required this.reason,
    required this.deviceToWorld,
    required this.observedAt,
    required this.tiltCorrectionApplied,
    this.gyroBiasCompensationApplied = false,
    this.gyroCalibrationPhase,
    this.gyroCalibrationReason,
  });

  final ARDeviceOrientationPhase phase;
  final ARDeviceOrientationReason reason;
  final ARQuaternion deviceToWorld;
  final DateTime observedAt;
  final bool tiltCorrectionApplied;
  final bool gyroBiasCompensationApplied;
  final ARGyroscopeCalibrationPhase? gyroCalibrationPhase;
  final ARGyroscopeCalibrationReason? gyroCalibrationReason;

  bool get isInitialized => phase != ARDeviceOrientationPhase.uninitialized;
}

/// Stateful complementary estimator with bounded gyro integration.
///
/// Input timestamps must be native monotonic nanoseconds from the same clock.
/// Accelerometer correction is applied only when magnitude is close to
/// standard gravity. This is a lightweight tilt stabilizer, not a calibrated
/// AHRS or a statistically quantified orientation solution.
class ARDeviceOrientationEstimator {
  ARDeviceOrientationEstimator({
    this.gravity = 9.80665,
    this.gravityTolerance = 1.5,
    this.maxIntegrationInterval = const Duration(milliseconds: 100),
    this.maxSensorSkew = const Duration(milliseconds: 30),
    this.maxAge = const Duration(milliseconds: 500),
    this.tiltCorrectionGain = 0.02,
  }) {
    if (!gravity.isFinite ||
        gravity <= 0 ||
        !gravityTolerance.isFinite ||
        gravityTolerance <= 0 ||
        maxIntegrationInterval <= Duration.zero ||
        maxSensorSkew < Duration.zero ||
        maxAge < Duration.zero ||
        !tiltCorrectionGain.isFinite ||
        tiltCorrectionGain < 0 ||
        tiltCorrectionGain > 1) {
      throw ArgumentError('Invalid orientation estimator configuration.');
    }
  }

  final double gravity;
  final double gravityTolerance;
  final Duration maxIntegrationInterval;
  final Duration maxSensorSkew;
  final Duration maxAge;
  final double tiltCorrectionGain;

  ARQuaternion _orientation = const ARQuaternion.identity();
  int? _lastGyroTimestampNanos;
  bool _initialized = false;
  ARDeviceOrientationPhase _phase = ARDeviceOrientationPhase.uninitialized;

  ARDeviceOrientationPhase get phase => _phase;
  ARQuaternion get deviceToWorld => _orientation;

  void reset() {
    _orientation = const ARQuaternion.identity();
    _lastGyroTimestampNanos = null;
    _initialized = false;
    _phase = ARDeviceOrientationPhase.uninitialized;
  }

  ARDeviceOrientationEstimate update({
    required ARSensorObservation accelerometer,
    required ARSensorObservation gyroscope,
    required DateTime now,
    ARGyroscopeCalibrationSnapshot? gyroCalibration,
  }) {
    ARDeviceOrientationEstimate reject(ARDeviceOrientationReason reason) {
      _phase = ARDeviceOrientationPhase.degraded;
      return _result(reason, now, false, gyroCalibration, false);
    }

    if (accelerometer.kind != ARSensorObservationKind.accelerometer ||
        gyroscope.kind != ARSensorObservationKind.gyroscope) {
      return reject(ARDeviceOrientationReason.invalidSensorPair);
    }
    if (accelerometer.unit != ARSensorObservationUnit.metresPerSecondSquared ||
        gyroscope.unit != ARSensorObservationUnit.radiansPerSecond) {
      return reject(ARDeviceOrientationReason.invalidUnit);
    }
    if (!accelerometer.hasFiniteValues || !gyroscope.hasFiniteValues) {
      return reject(ARDeviceOrientationReason.nonFiniteValues);
    }

    final instant = now.toUtc();
    for (final sample in <ARSensorObservation>[accelerometer, gyroscope]) {
      final age = instant.difference(sample.observedAt.toUtc());
      if (age.isNegative) return reject(ARDeviceOrientationReason.futureObservation);
      if (age > maxAge) return reject(ARDeviceOrientationReason.staleObservation);
    }

    final accelTime = accelerometer.sourceTimestampNanos;
    final gyroTime = gyroscope.sourceTimestampNanos;
    if (accelTime == null || gyroTime == null) {
      return reject(ARDeviceOrientationReason.missingNativeTimestamp);
    }
    if (accelTime < 0 || gyroTime < 0) {
      return reject(ARDeviceOrientationReason.invalidNativeTimestamp);
    }
    final skew = (accelTime - gyroTime).abs();
    if (skew > maxSensorSkew.inMicroseconds * 1000) {
      return reject(ARDeviceOrientationReason.excessiveSensorSkew);
    }

    final calibrationBiasCandidate =
        gyroCalibration?.calibratedBiasRadiansPerSecond;
    final calibrationExpiry = gyroCalibration?.expiresAt;
    final calibrationUsable = gyroCalibration?.isUsable == true &&
        calibrationBiasCandidate != null &&
        calibrationBiasCandidate.x.isFinite &&
        calibrationBiasCandidate.y.isFinite &&
        calibrationBiasCandidate.z.isFinite &&
        calibrationExpiry != null &&
        instant.isBefore(calibrationExpiry);
    // calibrationUsable already proves the candidate is non-null, so it is
    // promoted here without an assertion.
    final calibrationBias =
        calibrationUsable ? calibrationBiasCandidate : const ARVector3.zero();

    final acceleration = ARVector3(
      accelerometer.x,
      accelerometer.y,
      accelerometer.z,
    );
    final rawAngularVelocity = ARVector3(gyroscope.x, gyroscope.y, gyroscope.z);
    final angularVelocity = rawAngularVelocity - calibrationBias;
    final accelMagnitude = acceleration.length;
    if (accelMagnitude < 1e-6) {
      return reject(ARDeviceOrientationReason.accelerationNotGravityLike);
    }

    final gravityLike = (accelMagnitude - gravity).abs() <= gravityTolerance;
    if (!_initialized) {
      if (!gravityLike) {
        return reject(ARDeviceOrientationReason.accelerationNotGravityLike);
      }
      _orientation = ARQuaternion.fromToRotation(
        acceleration.normalized,
        ARVector3.up,
      ).normalized;
      _initialized = true;
      _phase = ARDeviceOrientationPhase.gravityReferenced;
      _lastGyroTimestampNanos = gyroTime;
      return _result(
        ARDeviceOrientationReason.initialized,
        now,
        false,
        gyroCalibration,
        false,
      );
    }

    final previous = _lastGyroTimestampNanos!;
    if (gyroTime <= previous) {
      return reject(ARDeviceOrientationReason.timestampRegression);
    }
    final deltaNanos = gyroTime - previous;
    final maxNanos = maxIntegrationInterval.inMicroseconds * 1000;
    if (deltaNanos > maxNanos) {
      // Never integrate across a gap. Re-reference tilt only if the
      // accelerometer is gravity-like; otherwise preserve the last estimate.
      if (gravityLike) {
        _orientation = ARQuaternion.fromToRotation(
          acceleration.normalized,
          ARVector3.up,
        ).normalized;
      }
      _lastGyroTimestampNanos = gyroTime;
      _phase = ARDeviceOrientationPhase.degraded;
      return _result(
        gravityLike
            ? ARDeviceOrientationReason.excessiveIntegrationInterval
            : ARDeviceOrientationReason.accelerationNotGravityLike,
        now,
        false,
        gyroCalibration,
        calibrationUsable,
      );
    }

    final dt = deltaNanos / 1000000000.0;
    final angularSpeed = angularVelocity.length;
    if (angularSpeed > 1e-9) {
      final deltaRotation = ARQuaternion.axisAngle(
        angularVelocity / angularSpeed,
        angularSpeed * dt,
      );
      _orientation = (_orientation * deltaRotation).normalized;
    }
    _lastGyroTimestampNanos = gyroTime;

    if (gravityLike) {
      var tiltCorrected = false;
      if (tiltCorrectionGain > 0) {
        // In the device frame, gravity-opposing specific force should align
        // with the world-up direction transformed back into device
        // coordinates.
        final expectedDeviceUp =
            _orientation.inverse.rotateVector(ARVector3.up).normalized;
        final measuredDeviceUp = acceleration.normalized;
        final correction = ARQuaternion.fromToRotation(
          measuredDeviceUp,
          expectedDeviceUp,
        );
        _orientation = (_orientation *
                ARQuaternion.slerp(
                  const ARQuaternion.identity(),
                  correction,
                  tiltCorrectionGain,
                ))
            .normalized;
        tiltCorrected = true;
      }
      // With a zero gain the estimate is gyroscope-only but still a valid
      // update; only a non-gravity-like accelerometer degrades it.
      _phase = ARDeviceOrientationPhase.gyroPropagated;
      return _result(
        ARDeviceOrientationReason.updated,
        now,
        tiltCorrected,
        gyroCalibration,
        calibrationUsable,
      );
    }

    _phase = ARDeviceOrientationPhase.degraded;
    return _result(
      ARDeviceOrientationReason.accelerationNotGravityLike,
      now,
      false,
      gyroCalibration,
      calibrationUsable,
    );
  }

  ARDeviceOrientationEstimate _result(
    ARDeviceOrientationReason reason,
    DateTime now,
    bool corrected,
    ARGyroscopeCalibrationSnapshot? calibration,
    bool compensationApplied,
  ) =>
      ARDeviceOrientationEstimate(
        phase: _phase,
        reason: reason,
        deviceToWorld: _orientation,
        observedAt: now.toUtc(),
        tiltCorrectionApplied: corrected,
        gyroBiasCompensationApplied: compensationApplied,
        gyroCalibrationPhase: calibration?.phase,
        gyroCalibrationReason: calibration?.reason,
      );
}
