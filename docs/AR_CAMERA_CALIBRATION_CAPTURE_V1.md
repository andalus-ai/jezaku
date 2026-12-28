# Camera calibration capture and validation pipeline (S23)

S23 defines a provider-neutral evidence pipeline around the S21 extrinsics and S22 intrinsics contracts. It records capture provenance, applies per-image quality gates, checks solver-produced reprojection summaries, and models human approval separately from mathematical validation.

## Capture evidence

- A capture session binds platform, exact device model, camera ID, camera coordinate frame, physical lens/module, image geometry, capture-pipeline version and lifecycle.
- Each frame records an artifact reference, SHA-256 digest, capture time, exact processed-image dimensions, expected/detected target corner counts, target coverage, caller-defined sharpness score and saturated-pixel fraction.
- Session construction rejects duplicate frame IDs, frames outside the session interval and image-dimension mismatches.
- Image bytes remain in application storage. The digest is caller-supplied; S23 does not fetch or independently hash image bytes.

## Quality and solver evidence

- ARCalibrationCapturePolicy evaluates corner completeness, target coverage, sharpness and saturation per frame.
- ARCalibrationFrameResidual records solver-produced sample count, RMS error and maximum error per frame.
- ARCalibrationValidationReport.evaluate requires a completed session, enough accepted frames, exactly one residual summary for every accepted frame, calibration-time freshness and configured aggregate RMS/maximum pixel-error thresholds.
- Aggregate RMS is weighted by each frame's residual sample count. Maximum error is the maximum across frames.
- Rejected frames do not contribute to solver residual gates.

## Human review boundary

A mathematically accepted report is validatedPendingHumanReview; it is not publishable by itself. ARCalibrationValidationReport carries the caller-supplied profile evidence digest; ARCalibrationProfileReview must match that exact digest and capture session. canPublish requires an approved decision, reviewer identity/time, an accepted report for the same session and digest, and review after validation. The caller/backend must independently verify the digest against the retained profile artifact.

This is a workflow contract, not an access-control system. The application/backend must authenticate reviewers, protect evidence, prevent digest substitution, audit decisions, and enforce publication authorization.

## Non-goals

S23 does not capture camera frames, detect calibration targets, compute sharpness/coverage from pixels, solve intrinsics/extrinsics, calculate reprojection residuals, validate SHA-256 against stored bytes, create S22 profiles, or establish physical accuracy. A caller-defined sharpness score is meaningful only with a documented metric/version and compatible policy.

## Device validation

SEN-79..83 are required before approving production profiles:
- SEN-79: recompute SHA-256 from retained source bytes and confirm immutable evidence retention.
- SEN-80: compare detected corner identities/counts against known target geometry across lighting, blur, glare and occlusion.
- SEN-81: correlate coverage/sharpness/saturation metrics with independently reviewed captures.
- SEN-82: compare solver residuals with independently measured target-board fixtures and verify weighted aggregation.
- SEN-83: verify reviewer authentication, audit trail, digest binding, rejection, revocation and publication denial without approval.

No physical calibration or image-capture accuracy is claimed by this contract or its unit tests.
