# Calibration trust runtime snapshot (S26c)

S26c introduces `ARCalibrationTrustRuntime`, an orchestration boundary for the S26 revocation ledger and S26b signing-key trust roots.

## Atomic state model

A single immutable `ARCalibrationTrustRuntimeSnapshot` contains:
- the monotonically increasing local snapshot revision;
- the accepted trust-manifest generation and complete key set;
- the revocation event cursor, last synchronization time and all digest-bound tombstones.

The host implements `ARCalibrationTrustRuntimeStore`. Its `commit` operation is a compare-and-swap transaction: it must atomically compare the expected revision and replace the complete snapshot. The runtime publishes the new in-memory snapshot only after durable commit succeeds. A storage exception or competing writer leaves the previous in-memory state unchanged.

## Startup and runtime behavior

Call `restore()` before accepting manifest updates, revocation pages or calibration use. Restore loads the complete snapshot in one operation and verifies the pinned root identity. A host must additionally authenticate and integrity-check its serialized record and protect the revision/generation from rollback.

Manifest updates are verified by the existing pinned-root verifier and committed as one complete snapshot. Revocation pages are verified through the S26b trust-aware event verifier before the updated cursor/tombstones are committed. The runtime profile gate delegates to the S26 digest-bound revocation ledger and fails closed for missing/stale synchronization or clock rollback.

## Required host guarantees

This is a provider-neutral persistence contract, not a concrete secure-storage implementation. Production adapters must:
- serialize the manifest, signing keys, cursor, synchronization timestamps and tombstones as one versioned record;
- use an atomic transaction or equivalent durable compare-and-swap;
- reject revision, manifest-generation, cursor and timestamp rollback;
- authenticate/encrypt local state as appropriate to the platform threat model;
- use rollback-resistant storage where high-assurance offline revocation is required;
- avoid exposing a profile from cache until restore and trust evaluation complete.

A normal file write, two independent preference keys or a cursor-only transaction does not satisfy this contract. A server-signed manifest is not itself proof that a local snapshot has not been rolled back.

## Deliberate boundaries

S26c does not add a concrete Ed25519 implementation, platform secure-storage adapter, backend trust-manifest publication endpoint, hardware anti-rollback primitive or automatic S24 resolver/cache interception. The host must still call `evaluateProfile` before returning cached calibration. The S24 in-memory registry is not made durable by this contract. These remain separate implementation slices; no offline revocation guarantee is claimed until a host adapter is integrated and tested.
