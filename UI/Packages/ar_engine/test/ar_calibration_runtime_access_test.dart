import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 31);
  final request = ARCalibrationResolutionRequest(
    identity: const ARCalibrationDeviceIdentity(
      platformId: 'android',
      deviceModelId: 'model-exact',
      cameraId: 'back',
      lensId: 'wide',
      sensorFrameId: 'sensor-frame',
      cameraFrameId: 'camera-frame',
    ),
    imageGeometry: ARCameraImageGeometry(
      sensorWidth: 100,
      sensorHeight: 100,
      cropLeft: 0,
      cropTop: 0,
      cropWidth: 100,
      cropHeight: 100,
      outputWidth: 100,
      outputHeight: 100,
      pipelineId: 'test-pipeline',
    ),
    sensorObservation: ARSensorObservation(
      kind: ARSensorObservationKind.gyroscope,
      observedAt: now,
      x: 0,
      y: 0,
      z: 0,
      unit: ARSensorObservationUnit.radiansPerSecond,
      coordinateFrameId: 'sensor-frame',
    ),
    now: now,
    maxCalibrationAge: const Duration(days: 30),
    maxRmsReprojectionErrorPixels: 1,
    maxMaxReprojectionErrorPixels: 2,
  );

  test('runtime access refuses resolution until trust restore', () async {
    final runtime = _runtime();
    final resolver = _resolver(runtime, now);
    final access = ARCalibrationRuntimeAccess(
      source: resolver,
      trustRuntime: runtime,
    );
    expect(await access.resolve(request), isNull);
  });

  test('cache rebuilds request and re-runs concrete resolver on every read',
      () async {
    final runtime = _runtime();
    expect(await runtime.restore(), ARCalibrationTrustRuntimeStatus.ready);
    final resolver = _resolver(runtime, now);
    final access = ARCalibrationRuntimeAccess(
      source: resolver,
      trustRuntime: runtime,
    );
    final cache = ARTrustedCalibrationProfileCache(access);
    var requestBuilds = 0;
    cache.remember('rear-camera', () {
      requestBuilds++;
      return request;
    });

    expect(await cache.read('rear-camera'), isNull);
    expect(await cache.read('rear-camera'), isNull);
    expect(requestBuilds, 2);
    expect(cache.length, 1);
    cache.invalidate('rear-camera');
    expect(await cache.read('rear-camera'), isNull);
    expect(cache.length, 0);
  });
}

ARTrustedCalibrationProfileResolver _resolver(
  ARCalibrationTrustRuntime runtime,
  DateTime now,
) => ARTrustedCalibrationProfileResolver(
  registry: ARCalibrationProfileRegistry(),
  trustRuntime: runtime,
  signatureVerifier: _NeverVerifier(),
  proofFor: (_, __) => null,
  now: () => now,
);

ARCalibrationTrustRuntime _runtime() => ARCalibrationTrustRuntime(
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
  ),
);

class _NeverVerifier implements ARCalibrationPackageSignatureVerifier {
  @override
  Future<bool> verifyEd25519({
    required List<int> publicKey,
    required List<int> message,
    required List<int> signature,
  }) async => false;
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
