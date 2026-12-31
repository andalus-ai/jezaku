# Atomic calibration root transition runtime (S26i)

S26i extends the S26c runtime snapshot so offline root anchors, trust-manifest state, and revocation state share one persistence revision.

## Atomic snapshot

`ARCalibrationTrustRuntimeSnapshot` now contains:
- active and emergency-recovery root anchors plus root-transition generation;
- the accepted manifest generation, key set and synchronization metadata;
- the revocation cursor, synchronization time and all digest-bound tombstones;
- one monotonically increasing local snapshot revision.

The host `ARCalibrationTrustRuntimeStore` must compare-and-swap and persist the complete snapshot as one durable transaction. A root transition is not active in memory until this commit succeeds. Failed storage and CAS conflicts leave root anchors, manifest and revocation state unchanged.

## Rotation and recovery

`rotateRoot` verifies the S26h dual-signature authorization against the current root and proposed root proof-of-possession. `recoverRoot` verifies the separate recovery-root authorization and proposed-root proof-of-possession. Both are serialized with manifest and revocation updates.

After a successful root transition, the previous manifest remains stored for generation/history continuity but no longer matches the active root ID. The runtime profile gate therefore fails closed, and revocation-page application is blocked, until a strictly higher-generation manifest signed by the new active root is verified and committed. The manifest update uses the current active root ID; it cannot silently continue trusting the old signer.

Restore accepts a persisted active-root change only when the recovery anchor still matches the independently provisioned recovery anchor and the persisted root generation is nonzero. A production store must authenticate the complete record and enforce anti-rollback of revision and root generation.

## Concurrency and host obligations

The runtime serializes asynchronous updates within one instance and uses store-level CAS for competing instances/processes. The host store remains responsible for cross-process atomicity, durable commit semantics, authenticated serialization, anti-rollback and secure key storage. A runtime mutex is not a substitute for database/secure-storage CAS.

The root-transition verifier is an injected signature boundary; use the concrete Ed25519 verifier and exact root public-key bytes. Recovery-root provisioning and replacement remain an out-of-band operational ceremony. Root transitions do not themselves refresh the trust manifest, revocation feed, or authorize calibration use.

## Validation boundaries

Contract tests cover restore gating, persisted rotation, commit failure, CAS conflict, recovery preservation of manifest/revocation state, persisted-root substitution and post-rotation manifest binding. Flutter tests, analyzer, formatter, cryptographic interoperability, secure-storage crash recovery and physical-device validation must run in CI/host integration before production rollout.
