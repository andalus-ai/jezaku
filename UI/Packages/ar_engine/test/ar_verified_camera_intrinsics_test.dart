import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final calibratedAt = DateTime.utc(2026, 12, 27);
  final now = DateTime.utc(2026, 12, 27, 0, 0, 10);
  final geometry = ARCameraImageGeometry(
    sensorWidth: 4000, sensorHeight: 3000,
    cropLeft: 500, cropTop: 250, cropWidth: 3000, cropHeight: 2000,
    outputWidth: 1500, outputHeight: 1000,
    pipelineId: 'camera-yuv-crop-scale-v1',
  );
  final intrinsics = ARCameraIntrinsics(
    fx: 900, fy: 910, cx: 750, cy: 500,
    imageWidth: 1500, imageHeight: 1000,
    distortion: const ARCameraLensDistortion(
      model: ARCameraDistortionModel.brownConrady,
      k1: -0.12, k2: 0.03, p1: 0.001, p2: -0.002,
    ),
  );
  final profile = ARVerifiedCameraIntrinsics(
    platformId: 'android', deviceModelId: 'ExamplePhone-1',
    cameraId: '0', cameraFrameId: 'android.camera.back.wide', lensId: 'back-wide-module-v1',
    calibrationMethod: 'checkerboard-rig-v1',
    evidenceReference: 'fixture://camera/example-phone-1/sen-74',
    calibrationToolVersion: 'calibrator-2.1',
    calibratedAt: calibratedAt, validUntil: DateTime.utc(2027, 1, 27),
    imageGeometry: geometry, intrinsics: intrinsics,
    rmsReprojectionErrorPixels: 0.35,
    maxReprojectionErrorPixels: 0.92,
  );

  ARCameraIntrinsics? resolve({
    String model = 'ExamplePhone-1',
    String camera = '0',
    String cameraFrame = 'android.camera.back.wide',
    String lens = 'back-wide-module-v1',
    ARCameraImageGeometry? imageGeometry,
    DateTime? at,
    Duration age = const Duration(days: 30),
    double rms = 0.5,
    double max = 1.0,
  }) => profile.resolve(
    platformId: 'android', deviceModelId: model, cameraId: camera, cameraFrameId: cameraFrame, lensId: lens,
    imageGeometry: imageGeometry ?? geometry, now: at ?? now,
    maxCalibrationAge: age,
    maxRmsReprojectionErrorPixels: rms,
    maxMaxReprojectionErrorPixels: max,
  );

  test('projects pinhole center and applies Brown-Conrady distortion', () {
    final center = ARCameraIntrinsics(
      fx: 800, fy: 800, cx: 320, cy: 240,
      imageWidth: 640, imageHeight: 480,
    ).project(0, 0, 2);
    expect(center!.x, 320);
    expect(center.y, 240);

    final distorted = intrinsics.project(0.5, 0.25, 1);
    final undistorted = ARCameraIntrinsics(
      fx: 900, fy: 910, cx: 750, cy: 500,
      imageWidth: 1500, imageHeight: 1000,
    ).project(0.5, 0.25, 1);
    expect(distorted, isNotNull);
    expect(distorted!.x, isNot(undistorted!.x));
    expect(distorted.y, isNot(undistorted.y));
  });

  test('rejects behind-camera and non-finite points', () {
    expect(intrinsics.project(0, 0, 0), isNull);
    expect(intrinsics.project(0, 0, -1), isNull);
    expect(intrinsics.project(double.nan, 0, 1), isNull);
  });

  test('resolves exact camera and image geometry only', () {
    expect(resolve(), same(intrinsics));
    expect(resolve(model: 'OtherPhone'), isNull);
    expect(resolve(camera: '1'), isNull);
    expect(resolve(cameraFrame: 'android.camera.front'), isNull);
    expect(resolve(lens: 'front-selfie'), isNull);
    expect(resolve(imageGeometry: ARCameraImageGeometry(
      sensorWidth: 4000, sensorHeight: 3000,
      cropLeft: 0, cropTop: 0, cropWidth: 4000, cropHeight: 3000,
      outputWidth: 1500, outputHeight: 1000,
      pipelineId: 'camera-yuv-crop-scale-v1',
    )), isNull);
    expect(resolve(imageGeometry: ARCameraImageGeometry(
      sensorWidth: 4000, sensorHeight: 3000,
      cropLeft: 500, cropTop: 250, cropWidth: 3000, cropHeight: 2000,
      outputWidth: 1500, outputHeight: 1000,
      pipelineId: 'different-rotation-or-resampler',
    )), isNull);
  });

  test('rejects stale, future, expired and excessive reprojection evidence', () {
    expect(resolve(age: const Duration(seconds: 1)), isNull);
    expect(resolve(at: calibratedAt.subtract(const Duration(seconds: 1))), isNull);
    expect(resolve(at: DateTime.utc(2027, 1, 27)), isNull);
    expect(resolve(rms: 0.2), isNull);
    expect(resolve(max: 0.8), isNull);
  });

  test('validates intrinsics dimensions and reprojection evidence', () {
    expect(() => ARVerifiedCameraIntrinsics(
      platformId: 'android', deviceModelId: 'ExamplePhone-1',
      cameraId: '0', cameraFrameId: 'android.camera.back.wide', lensId: 'back-wide-module-v1',
      calibrationMethod: 'rig', evidenceReference: 'fixture://test',
      calibratedAt: calibratedAt, validUntil: DateTime.utc(2027),
      imageGeometry: geometry,
      intrinsics: ARCameraIntrinsics(
        fx: 900, fy: 900, cx: 750, cy: 500,
        imageWidth: 640, imageHeight: 480,
      ),
      rmsReprojectionErrorPixels: 0.2,
      maxReprojectionErrorPixels: 0.4,
    ), throwsArgumentError);
    expect(() => ARVerifiedCameraIntrinsics(
      platformId: 'android', deviceModelId: 'ExamplePhone-1',
      cameraId: '0', cameraFrameId: 'android.camera.back.wide',
      lensId: 'back-wide-module-v1',
      calibrationMethod: 'rig', evidenceReference: 'fixture://test',
      calibratedAt: calibratedAt, validUntil: DateTime.utc(2027),
      imageGeometry: geometry, intrinsics: intrinsics,
      rmsReprojectionErrorPixels: 0.5,
      maxReprojectionErrorPixels: 0.4,
    ), throwsArgumentError);
  });
  test('image geometry fingerprint is stable and binds every pipeline field', () {
    final original = ARCameraImageGeometry(
      sensorWidth: 1920, sensorHeight: 1080, cropLeft: 0, cropTop: 0,
      cropWidth: 1920, cropHeight: 1080, outputWidth: 1920, outputHeight: 1080,
      pipelineId: 'camera-pipeline-v1',
    );
    final same = ARCameraImageGeometry(
      sensorWidth: 1920, sensorHeight: 1080, cropLeft: 0, cropTop: 0,
      cropWidth: 1920, cropHeight: 1080, outputWidth: 1920, outputHeight: 1080,
      pipelineId: 'camera-pipeline-v1',
    );
    final cropped = ARCameraImageGeometry(
      sensorWidth: 1920, sensorHeight: 1080, cropLeft: 8, cropTop: 0,
      cropWidth: 1912, cropHeight: 1080, outputWidth: 1920, outputHeight: 1080,
      pipelineId: 'camera-pipeline-v1',
    );
    expect(original.fingerprint, same.fingerprint);
    expect(original.fingerprint, hasLength(64));
    expect(original.fingerprint, isNot(cropped.fingerprint));
  });

  test('image geometry fingerprint rejects delimiter in pipeline identity', () {
    expect(() => ARCameraImageGeometry(
      sensorWidth: 1920, sensorHeight: 1080, cropLeft: 0, cropTop: 0,
      cropWidth: 1920, cropHeight: 1080, outputWidth: 1920, outputHeight: 1080,
      pipelineId: 'camera|pipeline',
    ), throwsArgumentError);
  });

}
