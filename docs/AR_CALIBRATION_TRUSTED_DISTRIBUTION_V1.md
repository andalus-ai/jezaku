# S25 — Trusted Calibration Distribution Service

## Scope

S24 introduced a provider-neutral in-memory registry and atomic resolver. S25 adds a durable Quarkus service in `Backend/camera` for publishing, resolving and revoking calibration packages. The service is intentionally separate from the Flutter runtime: clients receive a signed package and still perform S24 exact-identity and quality checks locally.

## Trust model

A package is publishable only when all of these conditions hold:

1. The publisher key ID is present in the operator-managed Ed25519 publisher trust store.
2. The publisher signature verifies over the raw 32-byte SHA-256 digest of the exact UTF-8 `profilePayload` string.
3. The reviewer key is cryptographically distinct from the publisher public key and is present in the independent reviewer trust store; aliasing the same public key under two IDs is rejected.
4. The reviewer signature verifies an approval attestation binding profile ID/version, platform, exact device model, camera, lens, sensor and camera frame IDs, image-geometry fingerprint, calibration and expiry timestamps, payload digest, S23 validation-session ID, reviewer ID and review timestamp.
5. The payload is valid JSON object text, the digest matches, and the calibration/review/expiry times are valid.

The reviewer attestation is an explicit trusted approval. The service does not independently rerun the S23 solver or prove that the reviewer inspected the physical evidence; the reviewer trust process must do that before signing. Empty trust stores reject every publication and revocation request. No keys or production calibration profiles are bundled.

## API

All endpoints are internal service-to-service operations. A user token is not accepted.

| Method | Path | Required service scope | Purpose |
| --- | --- | --- | --- |
| POST | `/camera/calibration-profiles` | `camera:calibration-registry-publish` | Publish a signed, approved package. |
| GET | `/camera/calibration-profiles/resolve` | `camera:calibration-registry-read` | Resolve one active package by exact identity. |
| POST | `/camera/calibration-profiles/{profileId}/versions/{version}/revoke` | `camera:calibration-registry-publish` | Revoke an active version using a publisher-signed reason. |
| GET | `/camera/calibration-profiles/{profileId}/versions/{version}/history` | `camera:calibration-registry-read` | Read ordered publication/revocation events. |\n| GET | `/camera/calibration-profiles/sync` | `camera:calibration-registry-read` | Ordered global event feed (S26). |

Resolve requires platform, exact device-model, camera, lens/module, sensor-frame, camera-frame and image-geometry fingerprint query values. The S24 client computes the fingerprint as lowercase SHA-256 of UTF-8 `JZ-CAMERA-IMAGE-GEOMETRY-V1|sensorWidth|sensorHeight|cropLeft|cropTop|cropWidth|cropHeight|outputWidth|outputHeight|pipelineId`; the pipeline ID cannot contain `|`. The reviewer/publisher pipeline must bind this fingerprint to the S22 geometry represented in the signed payload. It also accepts `maxCalibrationAgeSeconds`, defaulting to 30 days and bounded to ten years. The calibration validity deadline is exclusive. No approximate or newest-profile fallback exists.

## Signature wire format

Trust properties are:

- `JZ_CAMERA_PUBLISHER_KEYS`
- `JZ_CAMERA_REVIEWER_KEYS`

Each is a semicolon-separated list of `keyId=Base64(X.509 SubjectPublicKeyInfo Ed25519 public key)`. Manage private keys outside Jezaku (for example, a KMS/HSM); never put private key material in application configuration.

The publisher signs the raw 32-byte SHA-256 digest, not the hexadecimal digest string. The digest is calculated over the exact UTF-8 bytes of `profilePayload`. The service stores that original payload as TEXT so JSONB normalization cannot invalidate client-side signature verification.

The reviewer signs the UTF-8 bytes of this pipe-delimited attestation:

`JEZAKU-CALIBRATION-REVIEW-V1|profileId|version|platformId|deviceModelId|cameraId|lensId|sensorFrameId|cameraFrameId|imageGeometryFingerprint|calibratedAt|validUntil|lowercaseSha256|validationSessionId|reviewerId|reviewedAt|APPROVED`

Timestamps use Java `Instant.toString()` form. All attestation text fields reject the pipe delimiter. Revocation uses:

`JEZAKU-CALIBRATION-REVOKE-V2|profileId|version|lowercaseEvidenceDigest|reason|authenticatedServiceName` (S26; V1 signatures are not accepted by the V2 revoke endpoint).

## Persistence and lifecycle

Flyway creates a durable PostgreSQL profile table and an event table. A partial unique index allows only one ACTIVE profile for an exact hardware/frame/image identity. Profile versions increase monotonically per profile ID; a PostgreSQL transaction-scoped advisory lock serializes concurrent publishers for the same profile ID. A version can be revoked before another version for the same identity is published. Profile rows retain publisher and reviewer signatures, payload digest and validity metadata. The audit event table rejects UPDATE and DELETE through a database trigger, and published profile identity/payload/signatures are immutable (only ACTIVE → REVOKED is allowed); production DB roles must not own the schema, have DDL/trigger-disabling privileges, or have TRUNCATE rights on the audit table. Publication and revocation signatures are retained in the ordered audit history.

Publication and its audit event share the same JTA transaction. Revocation and its event also share one transaction. Expired rows remain historical but cannot resolve. Audit events are append-only against ordinary DML, not cryptographically chained or externally anchored; database administrators and backup/restore controls remain in the threat model.

## Operational requirements and limitations

- Configure production authentication and least-privilege service tokens for publisher/read scopes.
- Configure independent publisher and reviewer trust roots through secret/config management.
- Rotate trust roots using a controlled deployment; key revocation/rotation APIs are not included yet. See [S26 revocation synchronization](AR_CALIBRATION_REVOCATION_SYNC_V1.md) for the ordered event feed and digest-bound V2 revocation attestation.
- Independently verify S23 evidence and reviewer identity before issuing reviewer signatures.
- The profile payload is opaque to this service beyond JSON-object validation and digest verification; its schema and S21/S22 semantic consistency must be validated by the trusted review/publishing pipeline and the S24 client resolver.
- This stage does not implement marketplace UI, package CDN, offline cache, client revocation push, key transparency, HSM integration, remote reviewer workflow or production device profiles.
- The service does not claim physical accuracy. Device-specific calibration and camera/IMU synchronization still require physical validation.

## Validation

SEN-91..97 cover signatures, exact identity, freshness, revocation, uniqueness and audit behavior. Unit tests cover Ed25519 verification and attestation binding. Database integration, deployed authentication, key operations, client interoperability and physical device validation remain required before production rollout.
