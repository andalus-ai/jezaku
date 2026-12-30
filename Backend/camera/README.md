# Jezaku Camera Service

The camera service owns camera-context APIs and the trusted AR calibration profile registry.

## Calibration registry

See [Trusted Calibration Distribution](../../../docs/AR_CALIBRATION_TRUSTED_DISTRIBUTION_V1.md).

Internal endpoints:

- `POST /camera/calibration-profiles` — publish a publisher-signed package with independent reviewer approval.
- `GET /camera/calibration-profiles/resolve` — exact identity resolution with max-age policy.
- `POST /camera/calibration-profiles/{profileId}/versions/{version}/revoke` — publisher-signed revocation.
- `GET /camera/calibration-profiles/{profileId}/versions/{version}/history` — append-only lifecycle history.\n- `GET /camera/calibration-profiles/sync?afterSequence=0&limit=100` — globally ordered event feed (S26).

All endpoints require service tokens and their dedicated `camera:calibration-registry-*` scope. Production authentication is mandatory. The service rejects all package publication/revocation until publisher and reviewer Ed25519 trust roots are configured using `JZ_CAMERA_PUBLISHER_KEYS` and `JZ_CAMERA_REVIEWER_KEYS`.

Revocation signatures use the S26 V2 attestation, binding the exact evidence digest. The event feed exposes monotonic sequence cursors; sequence gaps are valid.\n\nThe service stores the exact UTF-8 signed payload in PostgreSQL TEXT, its SHA-256 digest, publisher/reviewer signatures and lifecycle events. Only one active profile per exact device/camera/lens/sensor-frame/camera-frame/image-geometry identity is allowed. There is no approximate fallback.

This service does not perform calibration, validate physical accuracy, execute the S23 solver, authenticate a reviewer outside the configured signing key, or distribute profiles through a marketplace/CDN. The trusted review pipeline must validate S21/S22/S23 semantics before signing.

## Calibration trust-manifest distribution (S26d)

- `POST /camera/calibration-trust-manifests` — publish an offline-root-signed manifest generation; requires the dedicated `camera:calibration-trust-manifest-publish` service scope.
- `GET /camera/calibration-trust-manifests/latest` — retrieve the latest immutable generation.
- `GET /camera/calibration-trust-manifests/{generation}` — retrieve an exact generation.

The service stores the exact S26b canonical payload and detached root signature, checks envelope consistency and monotonic generation, and never mutates or deletes published generations through ordinary DML. It does not own or verify the offline root. Consumers must verify the signature against their independently pinned root before applying the manifest. See [S26d trust-manifest registry](../../../docs/AR_CALIBRATION_TRUST_MANIFEST_REGISTRY_V1.md).
