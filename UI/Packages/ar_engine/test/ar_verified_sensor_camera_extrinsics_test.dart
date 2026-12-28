import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final calibratedAt = DateTime.utc(2026, 12, 27);
  final now = DateTime.utc(2026, 12, 27, 0, 0, 10);
  final spatial = ARSpatialTransform(
    sourceFrame: ARCoordinateFrame('android.sensor-event.device'),
    destinationFrame: ARCoordinateFrame('android.camera.back.wide'),
    pose: ARPose(
      position: const ARVector3(0.02, 0.03, 0.04),
      rotation: ARQuaternion.axisAngle(ARVector3.forward, 1.5707963267948966),
    ),
    observedAt: calibratedAt,
  );
  final profile = ARVerifiedSensorCameraExtrinsics(
    platformId: 'android',
    deviceModelId: 'ExamplePhone-1',
    sensorFrameId: 'android.sensor-event.device',
    cameraFrameId: 'android.camera.back.wide',
    cameraId: '0',
    lensId: 'back-wide-module-v1',
    calibrationMethod: 'checkerboard-rig-v1',
    evidenceReference: 'fixture://camera/example-phone-1/sen-70',
    calibrationToolVersion: 'calibrator-2.1',
    calibratedAt: calibratedAt,
    validUntil: DateTime.utc(2027, 1, 27),
    transform: spatial,
  );

  ARSensorObservation sample({String frame = 'android.sensor-event.device'}) =>
      ARSensorObservation(
        kind: ARSensorObservationKind.accelerometer,
        observedAt: calibratedAt,
        x: 1,
        y: 0,
        z: 0,
        unit: ARSensorObservationUnit.metresPerSecondSquared,
        accuracy: ARSensorObservationAccuracy.high,
        sourceTimestampNanos: 123456,
        coordinateFrameId: frame,
      );

  test('maps direction into exact camera frame without applying translation', () {
    final result = profile.transformObservationDirection(
      platformId: 'android',
      deviceModelId: 'ExamplePhone-1',
      cameraId: '0',
      lensId: 'back-wide-module-v1',
      observation: sample(),
      now: now,
      maxCalibrationAge: const Duration(days: 30),
    );
    expect(result, isNotNull);
    expect(result!.x.abs(), lessThan(1e-9));
    expect((result.y - 1).abs(), lessThan(1e-9));
    expect(result.z, closeTo(0, 1e-9));
    expect(result.coordinateFrameId, 'android.camera.back.wide');
    expect(result.unit, ARSensorObservationUnit.metresPerSecondSquared);
    expect(result.accuracy, ARSensorObservationAccuracy.high);
    expect(result.sourceTimestampNanos, 123456);
  });

  test('point transform applies rotation and metre translation', () {
    final point = profile.transformPoint(
      platformId: 'android',
      deviceModelId: 'ExamplePhone-1',
      cameraId: '0',
      lensId: 'back-wide-module-v1',
      evidenceSample: sample(),
      point: const ARVector3(1, 0, 0),
      now: now,
      maxCalibrationAge: const Duration(days: 30),
    );
    expect(point, isNotNull);
    expect(point!.x, closeTo(0.02, 1e-9));
    expect(point.y, closeTo(1.03, 1e-9));
    expect(point.z, closeTo(0.04, 1e-9));
  });

  test('fails closed for any device, camera, lens or frame mismatch', () {
    final cases = <({String platform, String model, String camera, String lens, ARSensorObservation observation})>[
      (platform: 'ios', model: 'ExamplePhone-1', camera: '0', lens: 'back-wide-module-v1', observation: sample()),
      (platform: 'android', model: 'OtherPhone', camera: '0', lens: 'back-wide-module-v1', observation: sample()),
      (platform: 'android', model: 'ExamplePhone-1', camera: '1', lens: 'back-wide-module-v1', observation: sample()),
      (platform: 'android', model: 'ExamplePhone-1', camera: '0', lens: 'front-selfie', observation: sample()),
      (platform: 'android', model: 'ExamplePhone-1', camera: '0', lens: 'back-wide-module-v1', observation: sample(frame: 'ios.core-motion.device')),
    ];
    for (final item in cases) {
      expect(profile.resolve(
        platformId: item.platform,
        deviceModelId: item.model,
        cameraId: item.camera,
        lensId: item.lens,
        observation: item.observation,
        now: now,
        maxCalibrationAge: const Duration(days: 30),
      ), isNull);
    }
  });

  test('rejects expired, stale, future and negative-age calibration windows', () {
    expect(profile.resolve(
      platformId: 'android', deviceModelId: 'ExamplePhone-1',
      cameraId: '0', lensId: 'back-wide-module-v1', observation: sample(),
      now: DateTime.utc(2027, 1, 27), maxCalibrationAge: const Duration(days: 60),
    ), isNull);
    expect(profile.resolve(
      platformId: 'android', deviceModelId: 'ExamplePhone-1',
      cameraId: '0', lensId: 'back-wide-module-v1', observation: sample(),
      now: now, maxCalibrationAge: const Duration(seconds: 1),
    ), isNull);
    expect(profile.resolve(
      platformId: 'android', deviceModelId: 'ExamplePhone-1',
      cameraId: '0', lensId: 'back-wide-module-v1', observation: sample(),
      now: calibratedAt.subtract(const Duration(seconds: 1)),
      maxCalibrationAge: const Duration(days: 30),
    ), isNull);
    expect(profile.resolve(
      platformId: 'android', deviceModelId: 'ExamplePhone-1',
      cameraId: '0', lensId: 'back-wide-module-v1', observation: sample(),
      now: now, maxCalibrationAge: const Duration(seconds: -1),
    ), isNull);
  });

  test('rejects invalid transform frame and non-unit rotation', () {
    expect(() => ARVerifiedSensorCameraExtrinsics(
      platformId: 'android', deviceModelId: 'ExamplePhone-1',
      sensorFrameId: 'wrong-frame', cameraFrameId: 'android.camera.back.wide',
      cameraId: '0', lensId: 'back-wide-module-v1',
      calibrationMethod: 'rig', evidenceReference: 'fixture://test',
      calibratedAt: calibratedAt, validUntil: DateTime.utc(2027),
      transform: spatial,
    ), throwsArgumentError);

    final invalidRotation = ARSpatialTransform(
      sourceFrame: ARCoordinateFrame('android.sensor-event.device'),
      destinationFrame: ARCoordinateFrame('android.camera.back.wide'),
      pose: const ARPose(
        position: ARVector3.zero(),
        rotation: ARQuaternion(0, 0, 0, 2),
      ),
      observedAt: calibratedAt,
    );
    expect(() => ARVerifiedSensorCameraExtrinsics(
      platformId: 'android', deviceModelId: 'ExamplePhone-1',
      sensorFrameId: 'android.sensor-event.device',
      cameraFrameId: 'android.camera.back.wide',
      cameraId: '0', lensId: 'back-wide-module-v1',
      calibrationMethod: 'rig', evidenceReference: 'fixture://test',
      calibratedAt: calibratedAt, validUntil: DateTime.utc(2027),
      transform: invalidRotation,
    ), throwsArgumentError);
  });
}
