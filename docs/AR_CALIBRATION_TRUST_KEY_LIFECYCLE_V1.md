# S26b — Calibration signing-key lifecycle and compromise recovery

## Scope

S26b adds a provider-neutral trust-manifest contract and key-lifecycle policy to the S26 revocation ledger. It governs publisher/reviewer signing keys used by calibration packages and signed registry events.

## Signed trust manifest

The engine exports `ARCalibrationTrustManifest` and `ARCalibrationSigningKey`. A manifest contains a monotonically increasing generation, UTC issue/expiry times, a pinned offline-root key ID, a signature and a unique list of key records. Each key record includes its public key, purpose (publisher/reviewer), status and validity interval.

The canonical signature payload is versioned as `JEZAKU-CALIBRATION-TRUST-MANIFEST-V1`. Key rows are sorted by key ID and timestamps use UTC ISO-8601. The signature field is excluded from the payload. A host-provided verifier validates the manifest using an independently pinned offline root. A manifest cannot authorize its own signing root.

Applying a manifest requires a strictly newer generation, non-regressing issue/synchronization times, valid structure and current validity window. Signature failure or any validation failure rejects the entire manifest without changing the previous immutable store.

## Rotation and emergency compromise

- **Active:** new signatures are accepted within the key validity window.
- **Retiring:** signatures created strictly before `retiredAt` remain acceptable during the manifest overlap window; new signatures at or after the cutoff are rejected.
- **Revoked:** all signatures from the key are rejected immediately, regardless of their signing timestamp or any retirement overlap.

The trust-aware event verifier composes key lifecycle policy with the host's real cryptographic event verifier. A valid Ed25519 signature from a revoked, unknown, expired or wrong-purpose key cannot advance the S26 revocation cursor.

The operator rotation sequence is: publish a newer root-signed manifest containing the replacement key and old key in retiring state; deploy clients and publishers; then publish a later manifest removing the old key or marking it revoked. For compromise, publish a new manifest that marks the affected key revoked immediately and distribute it through the trusted control plane. Offline clients remain bounded by their manifest freshness deadline and must fail closed when it expires.

## Root-anchor boundary

The manifest signer is an offline root pinned by the host. Publisher/reviewer key rotation is online through signed manifests. Rotation or compromise of the pinned offline root itself requires an out-of-band application/secure-enclave trust-anchor update or a separately designed dual-root transition protocol; a manifest cannot replace its own root. No self-authorized root rollover is allowed.

## Persistence and runtime integration

The trust store is immutable so the host can atomically persist the accepted manifest generation and complete key set alongside the S26 revocation ledger. Hosts must reject generation rollback after restart and commit the new manifest snapshot before exposing it to verification. Secure storage, rollback-resistant hardware counters, network distribution and server-side manifest publication are host/deployment responsibilities in this slice.

Use `ARCalibrationTrustAwareRegistryEventVerifier` when applying S26 sync pages. It checks the event signing key's purpose, validity, retirement/revocation status and manifest freshness before delegating signature verification to the host's Ed25519 verifier.

## Not included

- No concrete Ed25519 implementation or key parser is included in `ar_engine`.
- No backend trust-manifest publication endpoint, HSM/KMS integration, secure enclave persistence, hardware monotonic counter or push channel.
- No automatic validation of reviewer signatures on downloaded profile packages; consumers must evaluate both publisher and reviewer key IDs with the trust store before accepting a package.
- No offline guarantee after the last accepted manifest expires.
- Pinned offline-root rotation remains out-of-band as described above.

## Validation

SEN-103..108 cover deterministic manifest canonicalization, signature failure atomicity, generation rollback, active/retiring/revoked key behavior, purpose isolation, stale manifests, clock rollback and compromised-key rejection of registry events. Host cryptographic interoperability, durable anti-rollback storage and backend distribution integration remain required before production.
