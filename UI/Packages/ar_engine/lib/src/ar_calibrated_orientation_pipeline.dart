import 'ar_device_orientation_estimator.dart';
import 'ar_gyroscope_calibration_lifecycle.dart';
import 'ar_sensor_observation.dart';
import 'ar_stationary_assessment.dart';

/// Coordinates stationarity evidence, short-lived gyro calibration and tilt
/// estimation without hiding interruption or expiry transitions.
class ARCalibratedOrientationPipeline {
  ARCalibratedOrientationPipeline({
    ARDeviceOrientationEstimator? estimator,
    ARGyroscopeCalibrationLifecycle? calibrationLifecycle,
  })  : estimator = estimator ?? ARDeviceOrientationEstimator(),
        calibrationLifecycle =
            calibrationLifecycle ?? ARGyroscopeCalibrationLifecycle();

  final ARDeviceOrientationEstimator estimator;
  final ARGyroscopeCalibrationLifecycle calibrationLifecycle;

  ARGyroscopeCalibrationSnapshot observeStationaryWindow(
    ARStationaryAssessment assessment, {
    required DateTime now,
  }) =>
      calibrationLifecycle.observe(assessment, now: now);

  ARDeviceOrientationEstimate update({
    required ARSensorObservation accelerometer,
    required ARSensorObservation gyroscope,
    required DateTime now,
  }) {
    final calibration = calibrationLifecycle.snapshotAt(now);
    return estimator.update(
      accelerometer: accelerometer,
      gyroscope: gyroscope,
      now: now,
      gyroCalibration: calibration,
    );
  }

  /// Call whenever the sensor stream pauses, is lost, or its clock/session
  /// changes. Both orientation integration and calibration evidence reset.
  ARGyroscopeCalibrationSnapshot interrupt() {
    estimator.reset();
    return calibrationLifecycle.interrupt();
  }

  /// Explicitly resets both estimator and calibration lifecycle.
  ARGyroscopeCalibrationSnapshot reset() {
    estimator.reset();
    return calibrationLifecycle.reset();
  }
}
