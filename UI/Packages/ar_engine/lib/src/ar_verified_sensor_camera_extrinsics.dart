import 'ar_sensor_observation.dart';
import 'models/ar_spatial_transform.dart';
import 'models/ar_vector3.dart';

/// Explicit, device-specific sensor-to-camera extrinsic calibration.
///
/// This is separate from display orientation and from camera intrinsics.
/// The transform maps coordinates from the native sensor frame into the
/// named camera frame. Its pose translation is expressed in metres.
class ARVerifiedSensorCameraExtrinsics {
  ARVerifiedSensorCameraExtrinsics({
    required this.platformId,
    required this.deviceModelId,
    required this.sensorFrameId,
    required this.cameraFrameId,
    required this.cameraId,
    required this.lensId,
    required this.calibrationMethod,
    required this.evidenceReference,
    required this.calibratedAt,
    required this.validUntil,
    required this.transform,
    this.calibrationToolVersion,
  }) {
    if (platformId.trim().isEmpty ||
        deviceModelId.trim().isEmpty ||
        sensorFrameId.trim().isEmpty ||
        cameraFrameId.trim().isEmpty ||
        cameraId.trim().isEmpty ||
        lensId.trim().isEmpty ||
        calibrationMethod.trim().isEmpty ||
        evidenceReference.trim().isEmpty ||
        (calibrationToolVersion != null && calibrationToolVersion!.trim().isEmpty)) {
      throw ArgumentError('Camera extrinsics identity and evidence are required.');
    }
    if (transform.sourceFrame.value != sensorFrameId ||
        transform.destinationFrame.value != cameraFrameId) {
      throw ArgumentError('Camera extrinsics transform frame IDs do not match profile.');
    }
    final q = transform.pose.rotation;
    final qLength = q.length;
    if (!qLength.isFinite || (qLength - 1).abs() > 1e-6) {
      throw ArgumentError('Camera extrinsics rotation must be a unit quaternion.');
    }
    if (!validUntil.isAfter(calibratedAt)) {
      throw ArgumentError('Camera extrinsics validity must end after calibration.');
    }
  }

  final String platformId;
  final String deviceModelId;
  final String sensorFrameId;
  final String cameraFrameId;

  /// Exact native camera identity, not a camera-facing guess.
  final String cameraId;

  /// Exact physical lens/module identity supplied by the platform adapter.
  final String lensId;

  /// Calibration procedure identifier (for example, a documented rig/tool).
  final String calibrationMethod;
  final String evidenceReference;
  final String? calibrationToolVersion;
  final DateTime calibratedAt;
  final DateTime validUntil;
  final ARSpatialTransform transform;

  /// Resolve only for the exact device/camera/lens and a current calibration.
  ///
  /// No camera ID, lens, model, or coordinate-frame fallback is attempted.
  ARSpatialTransform? resolve({
    required String platformId,
    required String deviceModelId,
    required String cameraId,
    required String lensId,
    required ARSensorObservation observation,
    required DateTime now,
    required Duration maxCalibrationAge,
  }) {
    if (maxCalibrationAge.isNegative ||
        platformId != this.platformId ||
        deviceModelId != this.deviceModelId ||
        cameraId != this.cameraId ||
        lensId != this.lensId ||
        observation.coordinateFrameId != sensorFrameId ||
        !observation.hasFiniteValues ||
        now.isBefore(calibratedAt) ||
        !now.isBefore(validUntil) ||
        now.difference(calibratedAt) > maxCalibrationAge) {
      return null;
    }
    return transform;
  }

  /// Maps a sensor-frame direction/vector into the camera frame.
  ///
  /// Translation is intentionally excluded: acceleration, angular velocity
  /// and magnetic-field samples are vectors, not points. The returned sample
  /// keeps its original units and timestamps and receives the camera frame ID.
  ARSensorObservation? transformObservationDirection({
    required String platformId,
    required String deviceModelId,
    required String cameraId,
    required String lensId,
    required ARSensorObservation observation,
    required DateTime now,
    required Duration maxCalibrationAge,
  }) {
    final resolved = resolve(
      platformId: platformId,
      deviceModelId: deviceModelId,
      cameraId: cameraId,
      lensId: lensId,
      observation: observation,
      now: now,
      maxCalibrationAge: maxCalibrationAge,
    );
    if (resolved == null) return null;
    final vector = resolved.transformDirection(
      ARVector3(observation.x, observation.y, observation.z),
    );
    return ARSensorObservation(
      kind: observation.kind,
      observedAt: observation.observedAt,
      x: vector.x,
      y: vector.y,
      z: vector.z,
      unit: observation.unit,
      accuracy: observation.accuracy,
      sourceTimestampNanos: observation.sourceTimestampNanos,
      coordinateFrameId: cameraFrameId,
      displayOrientation: observation.displayOrientation,
    );
  }

  /// Maps a point, applying both rotation and metre-valued translation.
  ARVector3? transformPoint({
    required String platformId,
    required String deviceModelId,
    required String cameraId,
    required String lensId,
    required ARSensorObservation evidenceSample,
    required ARVector3 point,
    required DateTime now,
    required Duration maxCalibrationAge,
  }) {
    final resolved = resolve(
      platformId: platformId,
      deviceModelId: deviceModelId,
      cameraId: cameraId,
      lensId: lensId,
      observation: evidenceSample,
      now: now,
      maxCalibrationAge: maxCalibrationAge,
    );
    return resolved?.transformPoint(point);
  }
}
