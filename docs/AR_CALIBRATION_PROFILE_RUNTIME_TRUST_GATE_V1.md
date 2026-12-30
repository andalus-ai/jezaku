# S26e — Calibration Profile Runtime Trust Gate

S26e adds a fail-closed resolver decorator around the S24 exact-identity calibration registry.

## Enforcement

- Resolves one exact active S24 profile first.
- Requires publisher and reviewer signature proof bound to that immutable profile version and evidence digest.
- Checks publisher/reviewer key-purpose separation, key validity, retirement/revocation status and trust-manifest freshness using S26b.
- Verifies the publisher Ed25519 signature over the raw 32-byte SHA-256 evidence digest, matching S25.
- Verifies the reviewer Ed25519 signature over the exact UTF-8 attestation payload produced by the trusted publishing workflow.
- Applies the S26/S26c digest-bound revocation ledger gate before returning a trusted calibration.
- Returns no usable profile on missing, malformed, stale, invalid or revoked trust input.

## Host obligations and limits

ARCalibrationPackageSignatureVerifier is an injected synchronous Ed25519 primitive. The host must implement it with a vetted cryptographic provider and validate interoperability against the S25 Java signer. This package does not claim to ship a concrete Ed25519 implementation. The proof provider must return signatures for the exact immutable profile version, never another version. The reviewer payload must be the exact canonical byte sequence signed by S25 and bind profile ID, version, full device/camera/frame identity, image-geometry fingerprint, calibration/expiry times, evidence digest, validation session, reviewer identity/time and APPROVED.

The registry is in-memory, not a secure package store. Production hosts must persist trust state, profile data and proof associations; restore and anti-rollback checks must finish before serving cached profiles. This decorator must be the only path used by precision-sensitive consumers; direct calls to the underlying registry bypass the gate.

No key-generation, private-key storage, HSM/KMS, root rotation, secure-storage adapter, backend API client or physical accuracy guarantee is included.
