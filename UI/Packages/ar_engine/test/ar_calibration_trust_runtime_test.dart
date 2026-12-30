import 'package:flutter_test/flutter_test.dart';
import 'package:ar_engine/ar_engine.dart';

void main() {
  final issued = DateTime.utc(2026, 12, 1);
  final now = DateTime.utc(2026, 12, 2);

  ARCalibrationTrustRootStore roots({int generation = 0}) =>
      ARCalibrationTrustRootStore(pinnedRootKeyId: 'offline-root',
        generation: generation);

  test('requires restore before applying runtime trust updates', () async {
    final runtime = ARCalibrationTrustRuntime(
      store: _Store(), initialTrustRoots: roots());
    expect(await runtime.applyManifest(_manifest(issued), synchronizedAt: now,
      verifier: _ManifestVerifier()), ARCalibrationTrustRuntimeStatus.notRestored);
  });

  test('persists manifest generation before publishing it in memory', () async {
    final store = _Store();
    final runtime = ARCalibrationTrustRuntime(store: store, initialTrustRoots: roots());
    expect(await runtime.restore(), ARCalibrationTrustRuntimeStatus.ready);
    store.failNextCommit = true;
    expect(await runtime.applyManifest(_manifest(issued), synchronizedAt: now,
      verifier: _ManifestVerifier()), ARCalibrationTrustRuntimeStatus.persistenceFailure);
    expect(runtime.snapshot.trustRoots.generation, 0);
    expect(store.value, isNull);
    expect(await runtime.applyManifest(_manifest(issued), synchronizedAt: now,
      verifier: _ManifestVerifier()), ARCalibrationTrustRuntimeStatus.ready);
    expect(runtime.snapshot.trustRoots.generation, 1);
    expect(store.value!.trustRoots.generation, 1);
  });

  test('restores manifest and revocation ledger as one snapshot', () async {
    final original = ARCalibrationTrustRuntimeSnapshot(
      revision: 4,
      trustRoots: roots(generation: 3),
      revocationLedger: ARCalibrationRevocationLedger(
        cursor: 12, lastSynchronizedAt: now),
    );
    final store = _Store()..value = original;
    final runtime = ARCalibrationTrustRuntime(store: store, initialTrustRoots: roots());
    expect(await runtime.restore(), ARCalibrationTrustRuntimeStatus.ready);
    expect(runtime.snapshot.revision, 4);
    expect(runtime.snapshot.trustRoots.generation, 3);
    expect(runtime.snapshot.revocationLedger.cursor, 12);
  });

  test('CAS conflict leaves in-memory cursor and tombstones unchanged', () async {
    final store = _Store();
    final runtime = ARCalibrationTrustRuntime(store: store, initialTrustRoots: roots());
    await runtime.restore();
    store.rejectNextCommit = true;
    final result = await runtime.applyRevocationPage(
      ARCalibrationRegistrySyncPage(nextCursor: 0, highWatermark: 0,
        hasMore: false, events: const []),
      synchronizedAt: now, verifier: _EventVerifier());
    expect(result, ARCalibrationTrustRuntimeStatus.concurrentUpdate);
    expect(runtime.snapshot.revision, 0);
    expect(runtime.snapshot.revocationLedger.cursor, 0);
  });

  test('runtime profile gate rejects missing or stale revocation sync', () async {
    final runtime = ARCalibrationTrustRuntime(store: _Store(), initialTrustRoots: roots());
    await runtime.restore();
    expect(runtime.evaluateProfile(profileId: 'rear', version: 1,
      evidenceDigest: List.filled(64, 'a').join(), now: now,
      maximumOfflineAge: const Duration(hours: 1)),
      ARCalibrationTrustDecision.synchronizationStale);
  });
}

ARCalibrationTrustManifest _manifest(DateTime issued) => ARCalibrationTrustManifest(
  generation: 1, issuedAt: issued, expiresAt: issued.add(const Duration(days: 10)),
  rootKeyId: 'offline-root', signature: 'signature',
  keys: [ARCalibrationSigningKey(keyId: 'publisher', publicKeyBase64: 'cHVi',
    purpose: ARCalibrationSigningKeyPurpose.publisher,
    status: ARCalibrationSigningKeyStatus.active, validFrom: issued,
    validUntil: issued.add(const Duration(days: 9)))],
);

class _ManifestVerifier implements ARCalibrationTrustManifestVerifier {
  @override
  bool verify({required String pinnedRootKeyId, required String canonicalPayload,
    required String signature}) => signature == 'signature';
}
class _EventVerifier implements ARCalibrationRegistryEventVerifier {
  @override
  bool verify(ARCalibrationRegistrySyncEvent event) => true;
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
