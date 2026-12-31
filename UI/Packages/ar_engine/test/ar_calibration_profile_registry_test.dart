// ignore_for_file: deprecated_member_use\n\nimport 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final started = DateTime.utc(2026, 12, 1);
  final calibrated = started.add(const Duration(minutes: 4));
  final completed = started.add(const Duration(minutes: 5));
  final evaluated = started.add(const Duration(minutes: 6));
  final activated = started.add(const Duration(minutes: 7));
  final now = started.add(const Duration(minutes: 8));
  final digest = List.filled(64, 'b').join();
  final geometry = ARCameraImageGeometry(
    sensorWidth: 1920, sensorHeight: 1080, cropLeft: 0, cropTop: 0,
    cropWidth: 1920, cropHeight: 1080, outputWidth: 1920, outputHeight: 1080,
    pipelineId: 'camera-pipeline-v1',
  );

  ARCalibrationProfileRecord profile({
    String id = 'rear-wide-v1',
    int version = 1,
    String model = 'device-model-1',
    String camera = '0',
    String lens = 'wide',
    String sensorFrame = 'android.sensor-event.device',
    String cameraFrame = 'android.camera.back.wide',
    String? profileDigest,
  }) {
    final evidenceDigest = profileDigest ?? digest;
    final frame = ARCalibrationFrameEvidence(
      frameId: 'frame-1', capturedAt: started.add(const Duration(minutes: 1)),
      imageReference: 'capture://session/frame-1', sha256: List.filled(64, 'a').join(),
      imageWidth: 1920, imageHeight: 1080, expectedCornerCount: 20,
      detectedCornerCount: 20, targetCoverageFraction: 0.2,
      sharpnessScore: 100, saturatedPixelFraction: 0,
    );
    final session = ARCalibrationCaptureSession(
      sessionId: 'capture-session-1', platformId: 'android',
      deviceModelId: model, cameraId: camera, cameraFrameId: cameraFrame,
      lensId: lens, imageGeometry: geometry, startedAt: started,
      completedAt: completed, capturePipelineVersion: 'capture-v1',
      frames: [frame], state: ARCalibrationCaptureState.completed,
    );
    final report = ARCalibrationValidationReport.evaluate(
      session: session,
      capturePolicy: const ARCalibrationCapturePolicy(),
      validationPolicy: const ARCalibrationValidationPolicy(minimumAcceptedFrames: 1),
      residuals: const [ARCalibrationFrameResidual(
        frameId: 'frame-1', sampleCount: 20,
        rmsErrorPixels: 0.3, maximumErrorPixels: 0.8,
      )],
      profileEvidenceDigest: evidenceDigest,
      calibratedAt: calibrated,
      evaluatedAt: evaluated,
    );
    final review = ARCalibrationProfileReview(
      profileEvidenceDigest: evidenceDigest,
      validationSessionId: 'capture-session-1',
      decision: ARCalibrationReviewDecision.approved,
      reviewerId: 'reviewer-1',
      reviewedAt: evaluated.add(const Duration(seconds: 1)),
    );
    final intrinsics = ARVerifiedCameraIntrinsics(
      platformId: 'android', deviceModelId: model, cameraId: camera,
      cameraFrameId: cameraFrame, lensId: lens,
      calibrationMethod: 'checkerboard-v1',
      evidenceReference: 'evidence://camera/$id/$version',
      calibratedAt: calibrated,
      validUntil: DateTime.utc(2027, 6, 1),
      imageGeometry: geometry,
      intrinsics: ARCameraIntrinsics(
        fx: 1000, fy: 1000, cx: 960, cy: 540,
        imageWidth: 1920, imageHeight: 1080,
      ),
      rmsReprojectionErrorPixels: 0.3,
      maxReprojectionErrorPixels: 0.8,
    );
    final extrinsics = ARVerifiedSensorCameraExtrinsics(
      platformId: 'android', deviceModelId: model,
      sensorFrameId: sensorFrame, cameraFrameId: cameraFrame,
      cameraId: camera, lensId: lens, calibrationMethod: 'rig-v1',
      evidenceReference: 'evidence://extrinsics/$id/$version',
      calibratedAt: calibrated, validUntil: DateTime.utc(2027, 6, 1),
      transform: ARSpatialTransform(
        sourceFrame: ARCoordinateFrame(sensorFrame),
        destinationFrame: ARCoordinateFrame(cameraFrame),
        pose: const ARPose.identity(),
        observedAt: calibrated,
      ),
    );
    return ARCalibrationProfileRecord(
      profileId: id, version: version, evidenceDigest: evidenceDigest,
      intrinsics: intrinsics, extrinsics: extrinsics,
      validationReport: report, review: review,
    );
  }

  ARCalibrationResolutionRequest request({
    String model = 'device-model-1',
    String camera = '0',
    String lens = 'wide',
    String sensorFrame = 'android.sensor-event.device',
    String cameraFrame = 'android.camera.back.wide',
    ARCameraImageGeometry? imageGeometry,
    DateTime? at,
    Duration maxAge = const Duration(days: 365),
  }) => ARCalibrationResolutionRequest(
    identity: ARCalibrationDeviceIdentity(
      platformId: 'android', deviceModelId: model, cameraId: camera,
      lensId: lens, sensorFrameId: sensorFrame, cameraFrameId: cameraFrame,
    ),
    imageGeometry: imageGeometry ?? geometry,
    sensorObservation: ARSensorObservation(
      kind: ARSensorObservationKind.gyroscope, observedAt: now,
      x: 0, y: 0, z: 0,
      unit: ARSensorObservationUnit.radiansPerSecond,
      coordinateFrameId: sensorFrame,
    ),
    now: at ?? now,
    maxCalibrationAge: maxAge,
    maxRmsReprojectionErrorPixels: 1,
    maxMaxReprojectionErrorPixels: 2,
  );

  ARCalibrationProfileRegistry activeRegistry(ARCalibrationProfileRecord record) {
    final registry = ARCalibrationProfileRegistry();
    registry.register(record, at: activated.subtract(const Duration(seconds: 1)),
        actorId: 'registry-admin');
    registry.activate(profileId: record.profileId, version: record.version,
        at: activated, actorId: 'calibration-admin');
    return registry;
  }

  test('resolves intrinsics and extrinsics atomically for exact approved profile', () {
    final record = profile();
    final registry = activeRegistry(record);
    final result = registry.resolve(request());
    expect(result.isResolved, isTrue);
    expect(result.profile!.profileId, 'rear-wide-v1');
    expect(result.profile!.version, 1);
    expect(result.profile!.evidenceDigest, digest);
    expect(result.profile!.intrinsics.fx, 1000);
    expect(result.profile!.extrinsics.sourceFrame.value,
        'android.sensor-event.device');
    expect(registry.events.map((e) => e.action), [
      ARCalibrationRegistryAction.registered,
      ARCalibrationRegistryAction.activated,
    ]);
  });

  test('does not fall back across model, camera, lens or frame identities', () {
    final registry = activeRegistry(profile());
    for (final mismatch in [
      request(model: 'nearby-device-model'),
      request(camera: '1'),
      request(lens: 'telephoto'),
      request(sensorFrame: 'android.other-sensor-frame'),
      request(cameraFrame: 'android.camera.front'),
    ]) {
      expect(registry.resolve(mismatch).failure,
          ARCalibrationResolutionFailure.noExactActiveProfile);
    }
  });

  test('rejects missing, stale, expired and wrong-geometry calibration', () {
    final registry = activeRegistry(profile());
    expect(ARCalibrationProfileRegistry().resolve(request()).failure,
        ARCalibrationResolutionFailure.noExactActiveProfile);
    expect(registry.resolve(request(maxAge: const Duration(minutes: 1))).failure,
        ARCalibrationResolutionFailure.calibrationTooOld);
    expect(registry.resolve(request(at: DateTime.utc(2027, 6, 1))).failure,
        ARCalibrationResolutionFailure.profileExpired);
    expect(registry.resolve(request(at: now.add(const Duration(days: 200)))).failure,
        ARCalibrationResolutionFailure.profileExpired);
    final otherGeometry = ARCameraImageGeometry(
      sensorWidth: 1920, sensorHeight: 1080, cropLeft: 10, cropTop: 0,
      cropWidth: 1910, cropHeight: 1080, outputWidth: 1920, outputHeight: 1080,
      pipelineId: 'camera-pipeline-v1',
    );
    expect(registry.resolve(request(imageGeometry: otherGeometry)).failure,
        ARCalibrationResolutionFailure.imageGeometryMismatch);
  });

  test('revocation immediately removes profile from runtime resolution', () {
    final registry = activeRegistry(profile());
    expect(registry.resolve(request()).isResolved, isTrue);
    registry.revoke(profileId: 'rear-wide-v1', version: 1,
        at: now, actorId: 'security-admin', reason: 'calibration fixture withdrawn');
    expect(registry.resolve(request()).failure,
        ARCalibrationResolutionFailure.noExactActiveProfile);
    expect(registry.profiles.single.state, ARCalibrationRegistryState.revoked);
    expect(registry.events.last.reason, 'calibration fixture withdrawn');
  });

  test('rejects duplicate active exact matches as ambiguous, never chooses newest', () {
    final registry = activeRegistry(profile());
    final second = profile(id: 'rear-wide-v2', version: 2);
    registry.register(second, at: activated, actorId: 'registry-admin');
    registry.activate(profileId: second.profileId, version: second.version,
        at: activated, actorId: 'calibration-admin');
    expect(registry.resolve(request()).failure,
        ARCalibrationResolutionFailure.ambiguousActiveProfiles);
  });

  test('requires digest-bound approval and rejects malformed requests', () {
    expect(() => profile(profileDigest: List.filled(64, 'c').join()), returnsNormally);
    final registry = activeRegistry(profile());
    final invalid = ARCalibrationResolutionRequest(
      identity: const ARCalibrationDeviceIdentity(
        platformId: '', deviceModelId: 'device-model-1', cameraId: '0',
        lensId: 'wide', sensorFrameId: 'android.sensor-event.device',
        cameraFrameId: 'android.camera.back.wide',
      ),
      imageGeometry: geometry,
      sensorObservation: request().sensorObservation,
      now: now, maxCalibrationAge: const Duration(days: 1),
      maxRmsReprojectionErrorPixels: 1,
      maxMaxReprojectionErrorPixels: 2,
    );
    expect(registry.resolve(invalid).failure,
        ARCalibrationResolutionFailure.invalidRequest);
  });
}
