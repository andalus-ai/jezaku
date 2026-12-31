# S26k — S25 Calibration Signature Interoperability

## Purpose

S26k adds a shared golden fixture consumed by the Java camera backend and the Dart ar_engine package. Both runtimes verify the same publisher and reviewer Ed25519 signatures over byte-identical S25 messages.

The fixture is duplicated under backend test resources and Dart package test fixtures so each test suite can run independently. It contains fixed test-only keys and must never be used as a production trust root.

## Exact signed bytes

- Publisher signature input: the raw 32-byte SHA-256 digest of the exact UTF-8 profile payload. The hexadecimal digest is metadata; the signature is not over the 64-character hex string.
- Reviewer signature input: the exact UTF-8 bytes of the pipe-delimited JEZAKU-CALIBRATION-REVIEW-V1 attestation, including version, exact device/camera/frame identity, geometry fingerprint, canonical timestamps, digest, validation session, reviewer ID and APPROVED.
- Configured public keys use the S25 44-byte Ed25519 X.509 SubjectPublicKeyInfo representation. Dart extracts the raw 32-byte key only after the manifest/key trust policy has authenticated it.

## Timestamp precision contract

Java Instant retains nanoseconds while Dart DateTime retains microseconds. S25 profile publication now rejects timestamps whose nanosecond component is not divisible by 1,000. This ensures calibratedAt, validUntil and reviewedAt can be represented exactly by Dart before either runtime constructs or compares the reviewer attestation.

Canonical Java Instant.toString() values at whole-second, millisecond and microsecond precision are covered by the fixture. A timestamp with non-zero sub-microsecond digits is rejected; it must not be parsed and silently truncated by Dart. A value such as .123456000Z is representable as an instant but is not the canonical string emitted by Java Instant.toString(); the canonical form is .123456Z.

## Validation and remaining release gates

The Java test exercises the backend's actual CalibrationSignatureVerifier.sha256, reviewAttestation, publisher verification and reviewer verification. The Dart test independently hashes the payload, decodes the exact SPKI keys and verifies both signatures with ARCryptographyEd25519Verifier. Both suites also reject a tampered reviewer payload.

This is a cross-runtime golden-vector contract, not a production trust-root or signing-key deployment. The test keys are public fixture material only.

S26k does not complete the application-wide consumer migration. The host must still enumerate all precision-sensitive calibration consumers and caches, migrate them to ARCalibrationRuntimeAccess, retain leases rather than copied calibration values, and call revalidate with a fresh request immediately before applying calibration. Direct use of the deprecated low-level S24 registry remains a compatibility bypass until host call sites are audited and removed.

Flutter tests, analyzer, formatter, Maven tests and PostgreSQL integration tests were not run locally for this change. CI results must be checked on the pull request. Physical-device calibration accuracy and secure-storage anti-rollback are not claimed.
