# Calibration trust-manifest registry (S26d)

S26d adds a backend distribution registry for S26b trust manifests. It is intentionally separate from calibration profile publication and uses a dedicated service scope.

## API

- `POST /camera/calibration-trust-manifests` — append a new root-signed generation. Requires `camera:calibration-trust-manifest-publish`.
- `GET /camera/calibration-trust-manifests/latest` — retrieve the newest generation. Requires `camera:calibration-registry-read`.
- `GET /camera/calibration-trust-manifests/{generation}` — retrieve a specific immutable generation. Requires `camera:calibration-registry-read`.

The request contains generation, issued/expiry timestamps, root key ID, detached signature and the exact S26b canonical payload. The service checks envelope/header consistency, validity window, bounded payload size and strictly increasing generation. PostgreSQL advisory locking serializes publishers. Rows are append-only under ordinary DML.

## Trust boundary

The camera service does not possess the offline root private key and does not verify root signatures. It stores and distributes the exact canonical payload and detached signature. Every client must verify the signature using its independently pinned root before applying the manifest. TLS and service authentication protect transport and publisher authorization, but do not replace client signature verification.

The endpoint does not rotate the pinned offline root. Root replacement remains an out-of-band application or secure-enclave trust-anchor update. A compromised registry may withhold or delay manifests; clients must enforce manifest expiry and freshness and fail closed.

## Operations

Grant the new publish scope only to the dedicated trust-manifest publishing service. Existing calibration profile publishers do not automatically receive it. Configure `jezaku.camera.trust-manifest.max-payload-bytes` to a positive limit consistent with HTTP body limits.

## Boundaries

No concrete client Ed25519 verifier, platform secure-storage adapter, anti-rollback hardware, push channel, or automatic S24 cache interception is added here. This service stores signed material; it does not attest that the manifest signature is valid.
