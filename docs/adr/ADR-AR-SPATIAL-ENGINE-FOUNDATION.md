# ADR: Jezaku AR Spatial Engine Foundation

- Status: Proposed
- Date: 2026-12-23
- Decision owners: Jezaku maintainers

## Context

Jezaku needs reusable spatial contracts for poses, tracking, anchors, confidence, and device capabilities. Existing AR capture and viewer behavior must remain compatible, and the platform must remain provider-neutral without duplicating the native AR tracking stack.

## Decisions

1. Extend existing reusable AR packages before creating new packages or services.
2. Keep generic runtime contracts in the existing AR engine package; keep Jezaku-specific orchestration in the Jezaku AR adapter; keep product workflows in the Flutter app.
3. Treat coordinate frames, units, axis conventions, timestamps, and uncertainty as explicit contract data.
4. Keep native ARCore/ARKit tracking authoritative for provider-local tracking. Jezaku normalizes and orchestrates; it does not claim to replace SLAM.
5. Model confidence through explicit quality state, provenance, age, and uncertainty. A percentage is presentation-only and requires calibration evidence.
6. Treat provider anchor IDs as provider-scoped. Persistence and cross-device sharing are never inferred from geographic coordinates.
7. Treat backend authorization, frame visibility, and safety governance as authoritative. Client tracking quality may suppress or degrade an experience but cannot grant access.
8. Prefer additive, backward-compatible changes with adapters and documented deprecation.
9. Keep diagnostics privacy-minimized; raw camera and sensor streams are not telemetry defaults.

## Consequences

- Tests must cover frame mismatch, invalid transforms, tracking loss/recovery, capability absence, stale observations, and anchor provider mismatch.
- Existing frame visibility policy remains in its current owner and must not be duplicated.
- Physical-device measurements are required before asserting real-world accuracy or performance.
- Future extensions receive host-mediated capabilities, not native session access.

## Rejected alternatives

- A new microservice for every logical spatial capability: premature operational complexity.
- A new parallel spatial model in the app: creates competing sources of truth.
- Averaging all sensor confidence values into one score: statistically unsound.
- Treating GPS coordinates as persistent indoor anchors: insufficient spatial precision and semantics.
- Allowing extensions direct camera/session access: excessive security and privacy exposure.

## Review triggers

Revisit this ADR when the existing package boundaries cannot support a required capability, a new native provider is added, or measured device evidence demonstrates a need for a different tracking/fusion architecture.
