# S24 — Calibration Profile Registry and Runtime Resolver

## Purpose

S21 introduced exact sensor-to-camera extrinsics, S22 introduced camera intrinsics and image-pipeline identity, and S23 introduced capture evidence, mathematical validation and human review. S24 binds those independent contracts into one versioned profile and resolves the pair atomically at runtime.

The safety invariant is simple: **if Jezaku cannot find exactly one current, approved profile for the exact hardware and image pipeline, it must not apply a calibration.** It must not choose a nearby device model, camera family, lens, frame prefix, newest version or approximate match.

## Profile identity and contents

An `ARCalibrationProfileRecord` binds:

- Stable profile ID and positive version.
- Exact platform and device-model identity.
- Exact camera ID and physical lens/module ID.
- Exact sensor-frame and camera-frame IDs.
- S21 sensor-to-camera rigid extrinsics.
- S22 camera intrinsics, distortion and exact image geometry/pipeline.
- One shared calibration timestamp and exclusive validity deadline.
- S23 accepted validation report, reviewer decision and matching SHA-256 evidence digest.

The record constructor rejects incompatible intrinsics/extrinsics identity or validity intervals and rejects missing, rejected, pending or digest/session-mismatched human approval. The S23 digest remains a caller-provided evidence reference until the host/backend independently verifies it against retained artifacts.

## Lifecycle

The reference registry models:

1. **Draft** — validated and reviewed profile registered but not runtime eligible.
2. **Active** — explicit activation by an actor at a timestamp; eligible only while all runtime checks pass.
3. **Expired** — derived at resolution when the current time is before calibration or at/after the exclusive validity deadline. Expiration does not mutate the stored record.
4. **Revoked** — explicit lifecycle transition with actor, timestamp and reason; immediately excluded from resolution.
5. **Superseded** — reserved lifecycle state for a newer governed version; consumers must not interpret it as active.

Registration rejects duplicate profile ID/version. Multiple simultaneously active exact-identity profiles are treated as ambiguous. The resolver returns an error rather than choosing by version, insertion order or recency.

## Runtime resolution

The caller supplies exact hardware/frame identity, current image geometry, a sensor observation, current time, maximum calibration age and reprojection thresholds.

Resolution checks, in order:

- Request identity and policy validity.
- Exactly one active profile with an exact identity match.
- Sensor observation frame equals the calibrated sensor frame.
- Current time is not before calibration and is strictly before expiry.
- Calibration age is within caller policy.
- Image dimensions, crop, sensor geometry and pipeline ID match exactly.
- S22 reprojection RMS and maximum error are within caller thresholds.
- S21 extrinsics independently resolve against exact platform/device/camera/lens/frame and age.

Success returns both intrinsics and extrinsics from the same profile ID/version/digest. Failure returns a typed reason and no partial calibration. The resolver does not perform image rescaling, frame conversion, calibration estimation or camera selection.

## Extension and marketplace boundary

The record and registry are provider-neutral. A future device-profile marketplace can transport signed records and package them for local resolution, but marketplace distribution is intentionally not implemented here. A production service must add:

- Durable transactional storage and uniqueness constraints.
- Authenticated actor identities and role-based registration/activation/revocation authorization.
- Independent evidence artifact retrieval and digest verification.
- Tamper-evident audit history and immutable review records.
- Signed profile packages, publisher trust, version policy and rollback protection.
- Revocation propagation, offline cache policy and concurrency controls.
- Device attestation or a trusted platform identity source where available.

The Dart registry is an in-memory reference implementation. Its event list is diagnostic provenance, not a tamper-proof audit log or authorization boundary.

## Validation plan

See SEN-84..90 in `docs/AR_DEVICE_VALIDATION_V1.md`. Synthetic unit tests exercise exact matching, approval/digest binding, lifecycle, expiry, revocation, image geometry and ambiguity. Physical camera rigs, per-device fixtures and backend security tests remain mandatory before production enablement.

## Non-goals

S24 does not ship production calibration profiles, a calibration solver, camera capture adapters, device attestation, remote registry APIs, marketplace UI, signing infrastructure or physical accuracy claims.