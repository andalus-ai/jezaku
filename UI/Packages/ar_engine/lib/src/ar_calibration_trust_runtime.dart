import 'ar_calibration_revocation_ledger.dart';
import 'ar_calibration_root_anchor_lifecycle.dart';
import 'ar_cryptography_calibration_trust_manifest_verifier.dart';
import 'ar_calibration_trust_roots.dart';

/// One durable trust state: root anchors, manifest keys and revocation ledger.
class ARCalibrationTrustRuntimeSnapshot {
  const ARCalibrationTrustRuntimeSnapshot({
    required this.revision, required this.rootAnchors,
    required this.trustRoots, required this.revocationLedger,
  });
  final int revision;
  final ARCalibrationRootAnchorStore rootAnchors;
  final ARCalibrationTrustRootStore trustRoots;
  final ARCalibrationRevocationLedger revocationLedger;

  bool get isStructurallyValid => revision >= 0 &&
      rootAnchors.generation >= 0 &&
      rootAnchors.activeRoot.isStructurallyValid &&
      rootAnchors.recoveryRoot.isStructurallyValid &&
      rootAnchors.activeRoot.keyId != rootAnchors.recoveryRoot.keyId &&
      trustRoots.generation >= 0 && revocationLedger.cursor >= 0 &&
      (trustRoots.manifestSynchronizedAt == null || trustRoots.manifestSynchronizedAt!.isUtc) &&
      (revocationLedger.lastSynchronizedAt == null || revocationLedger.lastSynchronizedAt!.isUtc);

  ARCalibrationTrustRuntimeSnapshot next({
    ARCalibrationRootAnchorStore? rootAnchors,
    ARCalibrationTrustRootStore? trustRoots,
    ARCalibrationRevocationLedger? revocationLedger,
  }) => ARCalibrationTrustRuntimeSnapshot(
    revision: revision + 1, rootAnchors: rootAnchors ?? this.rootAnchors,
    trustRoots: trustRoots ?? this.trustRoots,
    revocationLedger: revocationLedger ?? this.revocationLedger);
}

/// Host store must atomically CAS and replace the complete snapshot.
abstract interface class ARCalibrationTrustRuntimeStore {
  Future<ARCalibrationTrustRuntimeSnapshot?> load();
  Future<bool> commit({required int expectedRevision,
    required ARCalibrationTrustRuntimeSnapshot next});
}

enum ARCalibrationTrustRuntimeStatus {
  ready, notRestored, concurrentUpdate, persistenceFailure,
  invalidTransition, updateInProgress,
}

/// Serializes root, manifest and revocation updates over one durable revision.
class ARCalibrationTrustRuntime {
  ARCalibrationTrustRuntime({
    required this.store, required ARCalibrationRootAnchorStore initialRootAnchors,
    required ARCalibrationTrustRootStore initialTrustRoots,
    this.maximumManifestAge = const Duration(days: 30),
    ARCalibrationRevocationLedger? initialLedger,
  }) : _snapshot = ARCalibrationTrustRuntimeSnapshot(
    revision: 0, rootAnchors: initialRootAnchors,
    trustRoots: initialTrustRoots,
    revocationLedger: initialLedger ?? ARCalibrationRevocationLedger());

  final ARCalibrationTrustRuntimeStore store;
  final Duration maximumManifestAge;
  ARCalibrationTrustRuntimeSnapshot _snapshot;
  bool _restored = false;
  bool _busy = false;
  ARCalibrationTrustRuntimeSnapshot get snapshot => _snapshot;
  bool get isRestored => _restored;

  Future<ARCalibrationTrustRuntimeStatus> restore() async {
    if (_busy) return ARCalibrationTrustRuntimeStatus.updateInProgress;
    _busy = true;
    try {
      final persisted = await store.load();
      if (persisted == null) {
        if (!_snapshot.isStructurallyValid ||
            _snapshot.trustRoots.pinnedRootKeyId != _snapshot.rootAnchors.activeRoot.keyId) {
          return ARCalibrationTrustRuntimeStatus.persistenceFailure;
        }
        _restored = true;
        return ARCalibrationTrustRuntimeStatus.ready;
      }
      if (!persisted.isStructurallyValid ||
          persisted.rootAnchors.recoveryRoot.keyId != _snapshot.rootAnchors.recoveryRoot.keyId ||
          persisted.rootAnchors.recoveryRoot.publicKeyBase64 != _snapshot.rootAnchors.recoveryRoot.publicKeyBase64 ||
          (persisted.rootAnchors.generation == 0 &&
           (persisted.rootAnchors.activeRoot.keyId != _snapshot.rootAnchors.activeRoot.keyId ||
            persisted.rootAnchors.activeRoot.publicKeyBase64 != _snapshot.rootAnchors.activeRoot.publicKeyBase64))) {
        return ARCalibrationTrustRuntimeStatus.persistenceFailure;
      }
      _snapshot = persisted;
      _restored = true;
      return ARCalibrationTrustRuntimeStatus.ready;
    } catch (_) {
      return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    } finally { _busy = false; }
  }

  Future<ARCalibrationTrustRuntimeStatus> rotateRoot({
    required ARCalibrationRootRotationAuthorization authorization,
    required DateTime now, required ARCalibrationRootSignatureVerifier verifier,
  }) => _transition(() => _snapshot.rootAnchors.rotate(
    authorization: authorization, now: now, verifier: verifier));

  Future<ARCalibrationTrustRuntimeStatus> recoverRoot({
    required ARCalibrationRootRecoveryAuthorization authorization,
    required DateTime now, required ARCalibrationRootSignatureVerifier verifier,
  }) => _transition(() => _snapshot.rootAnchors.recover(
    authorization: authorization, now: now, verifier: verifier));

  Future<ARCalibrationTrustRuntimeStatus> _transition(
    Future<ARCalibrationRootTransitionResult> Function() run) async {
    if (!_restored) return ARCalibrationTrustRuntimeStatus.notRestored;
    if (_busy) return ARCalibrationTrustRuntimeStatus.updateInProgress;
    _busy = true;
    try {
      final result = await run();
      if (!result.isAccepted || result.nextStore == null) {
        return ARCalibrationTrustRuntimeStatus.invalidTransition;
      }
      return await _commitLocked(_snapshot.next(rootAnchors: result.nextStore));
    } catch (_) {
      return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    } finally { _busy = false; }
  }

  Future<ARCalibrationTrustRuntimeStatus> applyManifest(
    ARCalibrationTrustManifest manifest, {
    required DateTime synchronizedAt,
    required ARCalibrationTrustManifestVerifier verifier,
  }) async {
    if (!_restored) return ARCalibrationTrustRuntimeStatus.notRestored;
    if (_busy) return ARCalibrationTrustRuntimeStatus.updateInProgress;
    _busy = true;
    try {
      final old = _snapshot.trustRoots;
      final rebased = ARCalibrationTrustRootStore(
        pinnedRootKeyId: _snapshot.rootAnchors.activeRoot.keyId,
        generation: old.generation, manifestIssuedAt: old.manifestIssuedAt,
        manifestExpiresAt: old.manifestExpiresAt,
        manifestSynchronizedAt: old.manifestSynchronizedAt, keys: old.keys);
      final next = rebased.applyManifest(manifest,
        synchronizedAt: synchronizedAt, verifier: verifier);
      return await _commitLocked(_snapshot.next(trustRoots: next));
    } catch (_) {
      return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    } finally { _busy = false; }
  }

  /// Preferred downloaded-manifest path: verifies the exact canonical
  /// payload with the concrete asynchronous pinned-root verifier before commit.
  Future<ARCalibrationTrustRuntimeStatus> applyManifestVerified(
    ARCalibrationTrustManifest manifest, {
    required DateTime synchronizedAt,
    required ARAsyncCalibrationTrustManifestVerifier verifier,
  }) async {
    if (!_restored) return ARCalibrationTrustRuntimeStatus.notRestored;
    if (_busy) return ARCalibrationTrustRuntimeStatus.updateInProgress;
    _busy = true;
    try {
      final old = _snapshot.trustRoots;
      final rebased = ARCalibrationTrustRootStore(
        pinnedRootKeyId: _snapshot.rootAnchors.activeRoot.keyId,
        generation: old.generation, manifestIssuedAt: old.manifestIssuedAt,
        manifestExpiresAt: old.manifestExpiresAt,
        manifestSynchronizedAt: old.manifestSynchronizedAt, keys: old.keys);
      final next = await applyCalibrationTrustManifestVerified(
        current: rebased, manifest: manifest,
        synchronizedAt: synchronizedAt, verifier: verifier);
      return await _commitLocked(_snapshot.next(trustRoots: next));
    } catch (_) {
      return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    } finally { _busy = false; }
  }

  Future<ARCalibrationTrustRuntimeStatus> applyRevocationPage(
    ARCalibrationRegistrySyncPage page, {
    required DateTime synchronizedAt,
    required ARCalibrationRegistryEventVerifier verifier,
  }) async {
    if (!_restored) return ARCalibrationTrustRuntimeStatus.notRestored;
    if (_busy) return ARCalibrationTrustRuntimeStatus.updateInProgress;
    _busy = true;
    try {
      if (_snapshot.trustRoots.pinnedRootKeyId != _snapshot.rootAnchors.activeRoot.keyId) {
        return ARCalibrationTrustRuntimeStatus.invalidTransition;
      }
      final ledger = _snapshot.revocationLedger.applyPage(page,
        synchronizedAt: synchronizedAt,
        verifier: ARCalibrationTrustAwareRegistryEventVerifier(
          trustRoots: _snapshot.trustRoots, cryptographicVerifier: verifier,
          now: () => synchronizedAt, maximumManifestAge: maximumManifestAge));
      return await _commitLocked(_snapshot.next(revocationLedger: ledger));
    } catch (_) {
      return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    } finally { _busy = false; }
  }

  Future<ARCalibrationTrustRuntimeStatus> _commitLocked(
    ARCalibrationTrustRuntimeSnapshot next) async {
    if (!next.isStructurallyValid) return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    try {
      final saved = await store.commit(expectedRevision: _snapshot.revision, next: next);
      if (!saved) return ARCalibrationTrustRuntimeStatus.concurrentUpdate;
      _snapshot = next;
      return ARCalibrationTrustRuntimeStatus.ready;
    } catch (_) { return ARCalibrationTrustRuntimeStatus.persistenceFailure; }
  }

  ARCalibrationTrustDecision evaluateProfile({
    required String profileId, required int version, required String evidenceDigest,
    required DateTime now, required Duration maximumOfflineAge,
  }) {
    if (!_restored ||
        _snapshot.trustRoots.pinnedRootKeyId != _snapshot.rootAnchors.activeRoot.keyId) {
      return ARCalibrationTrustDecision.synchronizationStale;
    }
    return _snapshot.revocationLedger.evaluate(profileId: profileId,
      version: version, evidenceDigest: evidenceDigest, now: now,
      maximumOfflineAge: maximumOfflineAge);
  }
}
