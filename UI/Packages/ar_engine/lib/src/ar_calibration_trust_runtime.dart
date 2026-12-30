import 'ar_calibration_revocation_ledger.dart';
import 'ar_calibration_trust_roots.dart';

/// One durable trust state. The revision covers both the accepted manifest
/// generation and the revocation cursor/tombstones; they must never be stored
/// independently.
class ARCalibrationTrustRuntimeSnapshot {
  const ARCalibrationTrustRuntimeSnapshot({
    required this.revision,
    required this.trustRoots,
    required this.revocationLedger,
  });

  final int revision;
  final ARCalibrationTrustRootStore trustRoots;
  final ARCalibrationRevocationLedger revocationLedger;

  bool get isStructurallyValid =>
      revision >= 0 &&
      trustRoots.generation >= 0 &&
      revocationLedger.cursor >= 0 &&
      (trustRoots.manifestSynchronizedAt == null ||
          trustRoots.manifestSynchronizedAt!.isUtc) &&
      (revocationLedger.lastSynchronizedAt == null ||
          revocationLedger.lastSynchronizedAt!.isUtc);

  ARCalibrationTrustRuntimeSnapshot next({
    ARCalibrationTrustRootStore? trustRoots,
    ARCalibrationRevocationLedger? revocationLedger,
  }) => ARCalibrationTrustRuntimeSnapshot(
    revision: revision + 1,
    trustRoots: trustRoots ?? this.trustRoots,
    revocationLedger: revocationLedger ?? this.revocationLedger,
  );
}

/// Host persistence contract. Implementations must atomically compare
/// expectedRevision and replace the complete snapshot, including manifest,
/// cursor and every tombstone. A false result means another writer won.
/// Implementations should use rollback-resistant storage for production.
abstract interface class ARCalibrationTrustRuntimeStore {
  Future<ARCalibrationTrustRuntimeSnapshot?> load();

  Future<bool> commit({
    required int expectedRevision,
    required ARCalibrationTrustRuntimeSnapshot next,
  });
}

enum ARCalibrationTrustRuntimeStatus {
  ready,
  notRestored,
  concurrentUpdate,
  persistenceFailure,
}

/// Coordinates manifest and revocation updates so neither becomes visible in
/// memory until the complete new trust snapshot has been durably committed.
class ARCalibrationTrustRuntime {
  ARCalibrationTrustRuntime({
    required this.store,
    required ARCalibrationTrustRootStore initialTrustRoots,
    this.maximumManifestAge = const Duration(days: 30),
    ARCalibrationRevocationLedger? initialLedger,
  }) : _snapshot = ARCalibrationTrustRuntimeSnapshot(
          revision: 0,
          trustRoots: initialTrustRoots,
          revocationLedger: initialLedger ?? ARCalibrationRevocationLedger(),
        );

  final ARCalibrationTrustRuntimeStore store;
  final Duration maximumManifestAge;
  ARCalibrationTrustRuntimeSnapshot _snapshot;
  bool _restored = false;

  ARCalibrationTrustRuntimeSnapshot get snapshot => _snapshot;
  bool get isRestored => _restored;

  Future<ARCalibrationTrustRuntimeStatus> restore() async {
    try {
      final persisted = await store.load();
      if (persisted == null) {
        _restored = true;
        return ARCalibrationTrustRuntimeStatus.ready;
      }
      if (!persisted.isStructurallyValid ||
          persisted.trustRoots.pinnedRootKeyId !=
              _snapshot.trustRoots.pinnedRootKeyId) {
        return ARCalibrationTrustRuntimeStatus.persistenceFailure;
      }
      _snapshot = persisted;
      _restored = true;
      return ARCalibrationTrustRuntimeStatus.ready;
    } catch (_) {
      return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    }
  }

  Future<ARCalibrationTrustRuntimeStatus> applyManifest(
    ARCalibrationTrustManifest manifest, {
    required DateTime synchronizedAt,
    required ARCalibrationTrustManifestVerifier verifier,
  }) async {
    if (!_restored) return ARCalibrationTrustRuntimeStatus.notRestored;
    try {
      final nextRoots = _snapshot.trustRoots.applyManifest(
        manifest,
        synchronizedAt: synchronizedAt,
        verifier: verifier,
      );
      return await _commit(_snapshot.next(trustRoots: nextRoots));
    } catch (_) {
      return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    }
  }

  Future<ARCalibrationTrustRuntimeStatus> applyRevocationPage(
    ARCalibrationRegistrySyncPage page, {
    required DateTime synchronizedAt,
    required ARCalibrationRegistryEventVerifier verifier,
  }) async {
    if (!_restored) return ARCalibrationTrustRuntimeStatus.notRestored;
    try {
      final nextLedger = _snapshot.revocationLedger.applyPage(
        page,
        synchronizedAt: synchronizedAt,
        verifier: ARCalibrationTrustAwareRegistryEventVerifier(
          trustRoots: _snapshot.trustRoots,
          cryptographicVerifier: verifier,
          now: () => synchronizedAt,
          maximumManifestAge: maximumManifestAge,
        ),
      );
      return await _commit(_snapshot.next(revocationLedger: nextLedger));
    } catch (_) {
      return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    }
  }

  Future<ARCalibrationTrustRuntimeStatus> _commit(
    ARCalibrationTrustRuntimeSnapshot next,
  ) async {
    try {
      final saved = await store.commit(
        expectedRevision: _snapshot.revision,
        next: next,
      );
      if (!saved) return ARCalibrationTrustRuntimeStatus.concurrentUpdate;
      _snapshot = next;
      return ARCalibrationTrustRuntimeStatus.ready;
    } catch (_) {
      return ARCalibrationTrustRuntimeStatus.persistenceFailure;
    }
  }

  ARCalibrationTrustDecision evaluateProfile({
    required String profileId,
    required int version,
    required String evidenceDigest,
    required DateTime now,
    required Duration maximumOfflineAge,
  }) => !_restored
      ? ARCalibrationTrustDecision.synchronizationStale
      : _snapshot.revocationLedger.evaluate(
    profileId: profileId,
    version: version,
    evidenceDigest: evidenceDigest,
    now: now,
    maximumOfflineAge: maximumOfflineAge,
  );
}

