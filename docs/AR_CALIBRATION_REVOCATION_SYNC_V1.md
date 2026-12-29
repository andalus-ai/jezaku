# S26 — Calibration revocation propagation and runtime trust

## Scope

S26 builds on the trusted package service in S25. It introduces an ordered registry event feed and a provider-neutral client revocation ledger. The core invariant is that a cached package is not trusted solely because it was successfully downloaded once.

This slice is the first synchronization boundary, not a complete production offline-cache implementation.

## Backend synchronization API

All registry endpoints remain internal service-to-service operations.

| Method | Path | Scope | Purpose |
| --- | --- | --- | --- |
| GET | `/camera/calibration-profiles/sync?afterSequence=0&limit=100` | `camera:calibration-registry-read` | Return an ordered page of registry events. |

The feed includes PUBLISHED and REVOKED events so clients can verify the publisher signature for every cursor advance. Each event carries a database-generated global `event_sequence`, event UUID, profile/version, action, actor, timestamp, evidence digest, signing key ID and signature. The page includes `nextCursor`, `highWatermark` and `hasMore`. Limits are 1–500.

Cursors are monotonic sequence positions, not timestamps or UUIDs. PostgreSQL identity sequences can contain gaps after rolled-back transactions; clients must require strict ordering, not contiguous integers. Event history is retained and append-only; no compaction or cursor reset is defined in this stage. A cursor ahead of the server watermark must be treated as registry rollback/restore and must not silently reset.

## Revocation signature V2

S26 changes the revocation attestation to bind the exact profile evidence digest:

`JEZAKU-CALIBRATION-REVOKE-V2|profileId|version|lowercaseEvidenceDigest|reason|authenticatedServiceName`

The publisher Ed25519 key signs the UTF-8 bytes of this exact attestation. The service loads the active profile digest before verification and then performs a compare-and-set state transition to REVOKED. The update and event append remain in one transaction. Old V1 revocation signatures are not accepted by this V2 path; operators must update their signing clients before deploying S26.

## Client ledger and offline policy

The engine exports:

- `ARCalibrationRegistrySyncEvent` and `ARCalibrationRegistrySyncPage` for the wire contract.
- `ARCalibrationRegistryEventVerifier`, an injected cryptographic verification boundary.
- `ARCalibrationRevocationLedger`, an immutable cursor and tombstone snapshot.
- `ARCalibrationTrustDecision`, which distinguishes trusted, revoked, stale synchronization, clock rollback and digest mismatch.

The ledger verifies every event before advancing the cursor, requires strictly increasing event sequence values, permits sequence gaps, binds tombstones to profile ID/version/evidence digest, and never clears a tombstone when a later publication event is received. A bad signature or malformed page rejects the entire page without producing a new ledger.

The runtime gate fails closed if there is no successful synchronization timestamp, if synchronization exceeds the caller's maximum offline age, if the local clock is earlier than the last synchronization, or if the profile version is revoked or its digest conflicts with the tombstone. High-precision placement must not use cached calibration after the configured freshness window.

The host must persist the complete ledger snapshot and cursor atomically in secure storage before exposing the new cursor. It must inject a real Ed25519 verifier backed by independently managed trust roots; the abstract verifier is not a cryptographic implementation. TLS and service authentication protect transport but do not replace event signature verification.

## Not included yet

- No concrete Ed25519 verifier or secure-storage adapter is bundled in `ar_engine`.
- No automatic wiring into `ARCalibrationProfileRegistry.resolve` or a production cache is enabled yet; host runtime must call the trust gate before using a cached profile.
- No signed server checkpoint protects against a compromised registry server omitting events. The authenticated registry service remains a trusted source for feed completeness.
- No trust-root manifest, key rotation API, emergency key-compromise distribution, HSM/KMS integration, push channel, event compaction or offline revocation guarantee is claimed.
- A device that remains offline beyond its maximum synchronization age must reject high-precision calibration use, even if it has never observed a revocation.

## Validation

SEN-98..102 cover event ordering and cursor replay, signature failure atomicity, digest-bound revocation, offline freshness, clock rollback and restart persistence. Unit tests exercise the provider-neutral ledger policy with an injected verifier. Database migration, authenticated endpoint integration, concrete Ed25519 interoperability, secure-storage atomicity and physical-device runtime integration remain required before production use.
