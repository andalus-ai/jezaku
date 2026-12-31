import 'package:flutter_test/flutter_test.dart';
import 'package:ar_engine/ar_engine.dart';

void main() {
  final now = DateTime.utc(2026, 12, 2);
  final issued = DateTime.utc(2026, 12, 1);
  ARCalibrationRootAnchor root(String id) =>
      ARCalibrationRootAnchor(keyId: id, publicKeyBase64: 'cHVi');
  ARCalibrationRootAnchorStore anchors() => ARCalibrationRootAnchorStore(
    activeRoot: root('offline-root'), recoveryRoot: root('recovery-root'));
  ARCalibrationTrustRootStore roots({int generation = 0}) =>
      ARCalibrationTrustRootStore(pinnedRootKeyId: 'offline-root', generation: generation);

  test('requires restore before root transitions', () async {
    final runtime = _runtime(_Store(), anchors(), roots());
    expect(await runtime.rotateRoot(authorization: _rotation(now), now: now,
      verifier: _RootVerifier()), ARCalibrationTrustRuntimeStatus.notRestored);
  });

  test('root rotation persists before becoming active and fails closed pending manifest', () async {
    final store = _Store();
    final runtime = _runtime(store, anchors(), roots());
    await runtime.restore();
    store.failNextCommit = true;
    expect(await runtime.rotateRoot(authorization: _rotation(now), now: now,
      verifier: _RootVerifier()), ARCalibrationTrustRuntimeStatus.persistenceFailure);
    expect(runtime.snapshot.rootAnchors.activeRoot.keyId, 'offline-root');
    expect(store.value, isNull);
    expect(await runtime.rotateRoot(authorization: _rotation(now), now: now,
      verifier: _RootVerifier()), ARCalibrationTrustRuntimeStatus.ready);
    expect(runtime.snapshot.rootAnchors.activeRoot.keyId, 'next-root');
    expect(store.value!.rootAnchors.activeRoot.keyId, 'next-root');
    expect(runtime.evaluateProfile(profileId: 'p', version: 1,
      evidenceDigest: List.filled(64, 'a').join(), now: now,
      maximumOfflineAge: const Duration(days: 1)),
      ARCalibrationTrustDecision.synchronizationStale);
  });

  test('CAS conflict leaves root and other state unchanged', () async {
    final store = _Store();
    final runtime = _runtime(store, anchors(), roots());
    await runtime.restore();
    store.rejectNextCommit = true;
    expect(await runtime.rotateRoot(authorization: _rotation(now), now: now,
      verifier: _RootVerifier()), ARCalibrationTrustRuntimeStatus.concurrentUpdate);
    expect(runtime.snapshot.revision, 0);
    expect(runtime.snapshot.rootAnchors.activeRoot.keyId, 'offline-root');
    expect(runtime.snapshot.revocationLedger.cursor, 0);
  });

  test('recovery preserves manifest generation and revocation cursor', () async {
    final original = ARCalibrationTrustRuntimeSnapshot(revision: 5,
      rootAnchors: anchors(), trustRoots: roots(generation: 4),
      revocationLedger: ARCalibrationRevocationLedger(cursor: 17, lastSynchronizedAt: now));
    final store = _Store()..value = original;
    final runtime = _runtime(store, anchors(), roots());
    expect(await runtime.restore(), ARCalibrationTrustRuntimeStatus.ready);
    final auth = ARCalibrationRootRecoveryAuthorization(
      generation: 2, compromisedRootKeyId: 'offline-root',
      recoveryRootKeyId: 'recovery-root', nextRoot: root('recovered-root'),
      activationAt: now.subtract(const Duration(minutes: 1)),
      expiresAt: now.add(const Duration(days: 1)), reason: 'Emergency recovery',
      recoveryRootSignature: 'recovery-root:payload',
      nextRootSignature: 'recovered-root:payload');
    expect(await runtime.recoverRoot(authorization: auth, now: now,
      verifier: _RootVerifier()), ARCalibrationTrustRuntimeStatus.ready);
    expect(runtime.snapshot.rootAnchors.activeRoot.keyId, 'recovered-root');
    expect(runtime.snapshot.trustRoots.generation, 4);
    expect(runtime.snapshot.revocationLedger.cursor, 17);
    expect(store.value!.revocationLedger.cursor, 17);
  });

  test('restore rejects recovery-anchor substitution', () async {
    final bad = ARCalibrationTrustRuntimeSnapshot(revision: 1,
      rootAnchors: ARCalibrationRootAnchorStore(
        activeRoot: root('offline-root'), recoveryRoot: root('attacker-recovery')),
      trustRoots: roots(), revocationLedger: ARCalibrationRevocationLedger());
    final runtime = _runtime(_Store()..value = bad, anchors(), roots());
    expect(await runtime.restore(), ARCalibrationTrustRuntimeStatus.persistenceFailure);
    expect(runtime.isRestored, isFalse);
  });

  test('committed root rotation restores with original recovery anchor', () async {
    final persisted = ARCalibrationTrustRuntimeSnapshot(revision: 2,
      rootAnchors: ARCalibrationRootAnchorStore(activeRoot: root('next-root'),
        recoveryRoot: root('recovery-root'), generation: 1),
      trustRoots: roots(), revocationLedger: ARCalibrationRevocationLedger(cursor: 9));
    final runtime = _runtime(_Store()..value = persisted, anchors(), roots());
    expect(await runtime.restore(), ARCalibrationTrustRuntimeStatus.ready);
    expect(runtime.snapshot.rootAnchors.activeRoot.keyId, 'next-root');
    expect(runtime.snapshot.revocationLedger.cursor, 9);
    expect(runtime.evaluateProfile(profileId: 'p', version: 1,
      evidenceDigest: List.filled(64, 'a').join(), now: now,
      maximumOfflineAge: const Duration(days: 1)),
      ARCalibrationTrustDecision.synchronizationStale);
  });

  test('verified manifest path checks the active root asynchronously', () async {
    final runtime = _runtime(_Store(), anchors(), roots());
    await runtime.restore();
    await runtime.rotateRoot(authorization: _rotation(now), now: now,
      verifier: _RootVerifier());
    final manifest = ARCalibrationTrustManifest(generation: 1,
      issuedAt: issued, expiresAt: issued.add(const Duration(days: 10)),
      rootKeyId: 'next-root', signature: 'signature', keys: [
        ARCalibrationSigningKey(keyId: 'publisher', publicKeyBase64: 'cHVi',
          purpose: ARCalibrationSigningKeyPurpose.publisher,
          status: ARCalibrationSigningKeyStatus.active, validFrom: issued,
          validUntil: issued.add(const Duration(days: 9)))]);
    expect(await runtime.applyManifestVerified(manifest, synchronizedAt: now,
      verifier: _AsyncManifestVerifier('next-root')), ARCalibrationTrustRuntimeStatus.ready);
    expect(runtime.snapshot.trustRoots.pinnedRootKeyId, 'next-root');
  });

  test('new active root must sign the replacement manifest', () async {
    final runtime = _runtime(_Store(), anchors(), roots());
    await runtime.restore();
    await runtime.rotateRoot(authorization: _rotation(now), now: now,
      verifier: _RootVerifier());
    final manifest = ARCalibrationTrustManifest(generation: 1,
      issuedAt: issued, expiresAt: issued.add(const Duration(days: 10)),
      rootKeyId: 'next-root', signature: 'signature', keys: [
        ARCalibrationSigningKey(keyId: 'publisher', publicKeyBase64: 'cHVi',
          purpose: ARCalibrationSigningKeyPurpose.publisher,
          status: ARCalibrationSigningKeyStatus.active, validFrom: issued,
          validUntil: issued.add(const Duration(days: 9)))]);
    expect(await runtime.applyManifest(manifest, synchronizedAt: now,
      verifier: _ManifestVerifier('next-root')), ARCalibrationTrustRuntimeStatus.ready);
    expect(runtime.snapshot.trustRoots.pinnedRootKeyId, 'next-root');
    expect(runtime.snapshot.trustRoots.generation, 1);
  });
}

ARCalibrationRootRotationAuthorization _rotation(DateTime now) =>
  ARCalibrationRootRotationAuthorization(generation: 1,
    currentRootKeyId: 'offline-root',
    nextRoot: ARCalibrationRootAnchor(keyId: 'next-root', publicKeyBase64: 'cHVi'),
    activationAt: now.subtract(const Duration(minutes: 1)),
    expiresAt: now.add(const Duration(days: 1)),
    currentRootSignature: 'offline-root:payload',
    nextRootSignature: 'next-root:payload');

ARCalibrationTrustRuntime _runtime(_Store store,
  ARCalibrationRootAnchorStore anchors, ARCalibrationTrustRootStore roots) =>
  ARCalibrationTrustRuntime(store: store, initialRootAnchors: anchors,
    initialTrustRoots: roots);

class _RootVerifier implements ARCalibrationRootSignatureVerifier {
  @override
  Future<bool> verify({required ARCalibrationRootAnchor root,
    required String canonicalPayload, required String signature}) async =>
      signature == '${root.keyId}:payload';
}
class _ManifestVerifier implements ARCalibrationTrustManifestVerifier {
  _ManifestVerifier(this.root);
  final String root;
  @override
  bool verify({required String pinnedRootKeyId, required String canonicalPayload,
    required String signature}) => pinnedRootKeyId == root && signature == 'signature';
}
class _Store implements ARCalibrationTrustRuntimeStore {
  ARCalibrationTrustRuntimeSnapshot? value;
  bool failNextCommit = false;
  bool rejectNextCommit = false;
  @override
  Future<ARCalibrationTrustRuntimeSnapshot?> load() async => value;
  @override
  Future<bool> commit({required int expectedRevision,
    required ARCalibrationTrustRuntimeSnapshot next}) async {
    if (failNextCommit) { failNextCommit = false; throw StateError('storage unavailable'); }
    if (rejectNextCommit) { rejectNextCommit = false; return false; }
    if ((value?.revision ?? 0) != expectedRevision ||
        next.revision != expectedRevision + 1) return false;
    value = next;
    return true;
  }
}

class _AsyncManifestVerifier implements ARAsyncCalibrationTrustManifestVerifier {
  _AsyncManifestVerifier(this.root);
  final String root;
  @override
  Future<bool> verify({required String pinnedRootKeyId,
    required String canonicalPayload, required String signature}) async =>
      pinnedRootKeyId == root && signature == 'signature';
}
