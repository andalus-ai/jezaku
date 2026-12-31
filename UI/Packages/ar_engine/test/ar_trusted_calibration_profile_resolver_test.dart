import 'dart:convert';

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _AcceptVerifier implements ARCalibrationPackageSignatureVerifier {
  @override
  Future<bool> verifyEd25519({
    required List<int> publicKey,
    required List<int> message,
    required List<int> signature,
  }) async =>
      publicKey.length == 32 && signature.length == 64 && message.isNotEmpty;
}

void main() {
  final started = DateTime.utc(2026, 12, 1);
  final calibrated = DateTime.utc(2026, 12, 1, 0, 4);
  final completed = DateTime.utc(2026, 12, 1, 0, 5);
  final evaluated = DateTime.utc(2026, 12, 1, 0, 6);
  final reviewed = DateTime.utc(2026, 12, 1, 0, 6, 1);
  final now = DateTime.utc(2026, 12, 31);
  final digest = List.filled(64, 'b').join();
  final geometry = ARCameraImageGeometry(
    sensorWidth: 1920,
    sensorHeight: 1080,
    cropLeft: 0,
    cropTop: 0,
    cropWidth: 1920,
    cropHeight: 1080,
    outputWidth: 1920,
    outputHeight: 1080,
    pipelineId: 'camera-pipeline-v1',
  );

  ARCalibrationProfileRecord makeProfile() {
    final frame = ARCalibrationFrameEvidence(
      frameId: 'frame-1',
      capturedAt: started.add(const Duration(minutes: 1)),
      imageReference: 'capture://session/frame-1',
      sha256: List.filled(64, 'a').join(),
      imageWidth: 1920,
      imageHeight: 1080,
      expectedCornerCount: 20,
      detectedCornerCount: 20,
      targetCoverageFraction: 0.2,
      sharpnessScore: 100,
      saturatedPixelFraction: 0,
    );
    final session = ARCalibrationCaptureSession(
      sessionId: 'capture-session-1',
      platformId: 'android',
      deviceModelId: 'device-model-1',
      cameraId: '0',
      cameraFrameId: 'android.camera.back.wide',
      lensId: 'wide',
      imageGeometry: geometry,
      startedAt: started,
      completedAt: completed,
      capturePipelineVersion: 'capture-v1',
      frames: [frame],
      state: ARCalibrationCaptureState.completed,
    );
    final report = ARCalibrationValidationReport.evaluate(
      session: session,
      capturePolicy: const ARCalibrationCapturePolicy(),
      validationPolicy: const ARCalibrationValidationPolicy(
        minimumAcceptedFrames: 1,
      ),
      residuals: const [
        ARCalibrationFrameResidual(
          frameId: 'frame-1',
          sampleCount: 20,
          rmsErrorPixels: 0.3,
          maximumErrorPixels: 0.8,
        ),
      ],
      profileEvidenceDigest: digest,
      calibratedAt: calibrated,
      evaluatedAt: evaluated,
    );
    final review = ARCalibrationProfileReview(
      profileEvidenceDigest: digest,
      validationSessionId: session.sessionId,
      decision: ARCalibrationReviewDecision.approved,
      reviewerId: 'reviewer-1',
      reviewedAt: reviewed,
    );
    final intrinsics = ARVerifiedCameraIntrinsics(
      platformId: 'android',
      deviceModelId: 'device-model-1',
      cameraId: '0',
      cameraFrameId: 'android.camera.back.wide',
      lensId: 'wide',
      calibrationMethod: 'checkerboard-v1',
      evidenceReference: 'evidence://camera/rear-wide-v1/1',
      calibratedAt: calibrated,
      validUntil: DateTime.utc(2027, 6, 1),
      imageGeometry: geometry,
      intrinsics: ARCameraIntrinsics(
        fx: 1000,
        fy: 1000,
        cx: 960,
        cy: 540,
        imageWidth: 1920,
        imageHeight: 1080,
      ),
      rmsReprojectionErrorPixels: 0.3,
      maxReprojectionErrorPixels: 0.8,
    );
    final extrinsics = ARVerifiedSensorCameraExtrinsics(
      platformId: 'android',
      deviceModelId: 'device-model-1',
      sensorFrameId: 'android.sensor-event.device',
      cameraFrameId: 'android.camera.back.wide',
      cameraId: '0',
      lensId: 'wide',
      calibrationMethod: 'rig-v1',
      evidenceReference: 'evidence://extrinsics/rear-wide-v1/1',
      calibratedAt: calibrated,
      validUntil: DateTime.utc(2027, 6, 1),
      transform: ARSpatialTransform(
        sourceFrame: const ARCoordinateFrame('android.sensor-event.device'),
        destinationFrame: const ARCoordinateFrame('android.camera.back.wide'),
        pose: const ARPose.identity(),
        observedAt: calibrated,
      ),
    );
    final registry = ARCalibrationProfileRegistry();
    registry.register(
      ARCalibrationProfileRecord(
        profileId: 'rear-wide-v1',
        version: 1,
        evidenceDigest: digest,
        intrinsics: intrinsics,
        extrinsics: extrinsics,
        validationReport: report,
        review: review,
      ),
      at: now.subtract(const Duration(seconds: 1)),
      actorId: 'registry-admin',
    );
    registry.activate(
      profileId: 'rear-wide-v1',
      version: 1,
      at: now,
      actorId: 'calibration-admin',
    );
    return registry.profiles.single;
  }

  ARCalibrationResolutionRequest makeRequest() => ARCalibrationResolutionRequest(
    identity: const ARCalibrationDeviceIdentity(
      platformId: 'android',
      deviceModelId: 'device-model-1',
      cameraId: '0',
      lensId: 'wide',
      sensorFrameId: 'android.sensor-event.device',
      cameraFrameId: 'android.camera.back.wide',
    ),
    imageGeometry: geometry,
    sensorObservation: ARSensorObservation(
      kind: ARSensorObservationKind.gyroscope,
      observedAt: now,
      x: 0,
      y: 0,
      z: 0,
      unit: ARSensorObservationUnit.radiansPerSecond,
      coordinateFrameId: 'android.sensor-event.device',
    ),
    now: now,
    maxCalibrationAge: const Duration(days: 365),
    maxRmsReprojectionErrorPixels: 1,
    maxMaxReprojectionErrorPixels: 2,
  );

  ARCalibrationTrustRuntime makeRuntime() {
    final publisherBytes = List<int>.filled(32, 1);
    final reviewerBytes = List<int>.filled(32, 2);
    final publisher = ARCalibrationSigningKey(
      keyId: 'publisher-1',
      publicKeyBase64: base64Encode(publisherBytes),
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      status: ARCalibrationSigningKeyStatus.active,
      validFrom: DateTime.utc(2026, 1, 1),
      validUntil: DateTime.utc(2027, 1, 1),
    );
    final reviewer = ARCalibrationSigningKey(
      keyId: 'reviewer-1',
      publicKeyBase64: base64Encode(reviewerBytes),
      purpose: ARCalibrationSigningKeyPurpose.reviewer,
      status: ARCalibrationSigningKeyStatus.active,
      validFrom: DateTime.utc(2026, 1, 1),
      validUntil: DateTime.utc(2027, 1, 1),
    );
    return ARCalibrationTrustRuntime(
      store: _Store(),
      initialRootAnchors: const ARCalibrationRootAnchorStore(
        activeRoot: ARCalibrationRootAnchor(
          keyId: 'offline-root',
          publicKeyBase64: 'cHVi',
        ),
        recoveryRoot: ARCalibrationRootAnchor(
          keyId: 'recovery-root',
          publicKeyBase64: 'cmVj',
        ),
      ),
      initialTrustRoots: ARCalibrationTrustRootStore(
        pinnedRootKeyId: 'offline-root',
        generation: 1,
        manifestIssuedAt: DateTime.utc(2026, 12, 1),
        manifestExpiresAt: DateTime.utc(2027, 1, 15),
        manifestSynchronizedAt: now,
        keys: {'publisher-1': publisher, 'reviewer-1': reviewer},
      ),
      initialLedger: ARCalibrationRevocationLedger(
        lastSynchronizedAt: now,
      ),
    );
  }

  String attestation(ARCalibrationProfileRecord profile, {String? profileId}) {
    final review = profile.review;
    String javaInstant(DateTime value) =>
        value.toIso8601String().replaceFirst('.000Z', 'Z');
    return [
      'JEZAKU-CALIBRATION-REVIEW-V1',
      profileId ?? profile.profileId,
      profile.version.toString(),
      profile.identity.platformId,
      profile.identity.deviceModelId,
      profile.identity.cameraId,
      profile.identity.lensId,
      profile.identity.sensorFrameId,
      profile.identity.cameraFrameId,
      profile.intrinsics.imageGeometry.fingerprint,
      javaInstant(profile.intrinsics.calibratedAt),
      javaInstant(profile.intrinsics.validUntil),
      profile.evidenceDigest.toLowerCase(),
      review.validationSessionId,
      review.reviewerId!,
      javaInstant(review.reviewedAt!),
      'APPROVED',
    ].join('|');
  }

  ARTrustedCalibrationProfileResolver resolver(
    ARCalibrationProfileRecord profile,
    ARCalibrationTrustRuntime runtime, {
    String? reviewerPayload,
  }) => ARTrustedCalibrationProfileResolver(
    registry: _activeRegistry(profile, now),
    trustRuntime: runtime,
    signatureVerifier: _AcceptVerifier(),
    proofFor: (_, __) => ARCalibrationProfileTrustProof(
      publisherKeyId: 'publisher-1',
      publisherSignedAt: DateTime.utc(2026, 12, 1),
      publisherSignatureBase64: base64Encode(List<int>.filled(64, 3)),
      reviewerKeyId: 'reviewer-1',
      reviewerSignatureBase64: base64Encode(List<int>.filled(64, 4)),
      reviewerAttestationPayload: reviewerPayload ?? attestation(profile),
    ),
    now: () => now,
  );

  test('verifies publisher/reviewer proof and exact S25 profile binding', () async {
    final profile = makeProfile();
    final runtime = makeRuntime();
    expect(await runtime.restore(), ARCalibrationTrustRuntimeStatus.ready);
    final result = await resolver(profile, runtime).resolve(makeRequest());
    expect(result.isTrusted, isTrue);
    expect(result.profile!.profileId, profile.profileId);
    expect(result.trustRevision, runtime.snapshot.revision);
  });

  test('rejects a validly signed reviewer payload for another profile', () async {
    final profile = makeProfile();
    final runtime = makeRuntime();
    expect(await runtime.restore(), ARCalibrationTrustRuntimeStatus.ready);
    final result = await resolver(
      profile,
      runtime,
      reviewerPayload: attestation(profile, profileId: 'different-profile'),
    ).resolve(makeRequest());
    expect(result.isTrusted, isFalse);
    expect(result.failure, ARCalibrationProfileTrustFailure.malformedProof);
  });
}

ARCalibrationProfileRegistry _activeRegistry(
  ARCalibrationProfileRecord profile,
  DateTime now,
) {
  final registry = ARCalibrationProfileRegistry();
  registry.register(
    profile,
    at: now.subtract(const Duration(seconds: 1)),
    actorId: 'registry-admin',
  );
  registry.activate(
    profileId: profile.profileId,
    version: profile.version,
    at: now,
    actorId: 'calibration-admin',
  );
  return registry;
}

class _Store implements ARCalibrationTrustRuntimeStore {
  @override
  Future<ARCalibrationTrustRuntimeSnapshot?> load() async => null;

  @override
  Future<bool> commit({
    required int expectedRevision,
    required ARCalibrationTrustRuntimeSnapshot next,
  }) async =>
      false;
}
