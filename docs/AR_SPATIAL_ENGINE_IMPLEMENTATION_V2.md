# AR Spatial Engine Foundation V2

> Status: incremental implementation in progress. Delivered slices are listed below; provider integration, execution of authored tests, and physical-device validation remain outstanding.

## Goal

Establish one provider-neutral spatial contract for Jezaku experiences while preserving existing frame visibility, placement, capture, and sync behavior. Implement in small, testable increments inside the existing Flutter app and reusable AR packages. Do not create new deployable services or packages until code ownership requires them.

## Existing implementation boundaries

- The Flutter product app owns capture/viewer workflows and composition.
- Reusable AR runtime behavior belongs in the existing `UI/Packages/ar_engine/` package.
- Jezaku-specific provider/workflow adapters belong in `UI/Packages/jezaku_ar/`.
- Test doubles and reusable fixtures belong in `UI/Packages/ar_engine_testkit/`.
- Existing frame visibility remains solely owned by `UI/jezaku/lib/features/ar_viewer/visibility/`.
- Existing capture metadata and memory sync contracts must be extended additively; do not fork a second source of truth.

Before changing code, inspect the package-scoped AGENTS files, package exports, platform adapters, models, tests, and app integration points.

## V2 contract set

The following are conceptual names. Match established package naming and avoid duplicate public types if equivalent types already exist.

### Spatial pose

A pose is a timestamped transform between explicitly named coordinate frames.

Required semantics:
- translation in metres;
- rotation as a normalized quaternion;
- source and destination frame identifiers;
- monotonic/session timestamp plus wall-clock timestamp only when needed;
- provider/session identity;
- optional uncertainty metadata;
- coordinate convention and handedness documented at adapter boundary.

Never mix WGS84 latitude/longitude degrees with local metric coordinates. Never silently reinterpret an AR session pose as a geographic pose.

### Spatial confidence

Confidence is not an arbitrary percentage and must not be derived by averaging unrelated sensor scores.

Represent:
- quality state: unavailable, low, limited, good;
- source/provenance and observation time;
- position uncertainty (horizontal/vertical, metres);
- orientation uncertainty (degrees);
- tracking state and reason;
- validity/staleness;
- optional calibrated score only when its calibration method and population are documented.

Consumers make policy decisions from explicit uncertainty and state. A UI percentage, if later used, is a presentation derived from calibrated data and must not imply statistical certainty without evidence.

### Tracking state

Normalize provider states into initializing, tracking, limited, lost, relocalizing, stopped, unsupported, and error. Preserve provider-specific reason codes as opaque diagnostic metadata. State transitions must be observable and testable.

When tracking is lost or limited, precision-dependent interactions and placement must be suppressed or degraded. On recovery, revalidate anchors and policy before restoring interactions.

### Anchor reference

Represent an anchor reference with:
- stable Jezaku identifier;
- provider and provider-scoped identifier;
- anchor kind and coordinate frame;
- session scope or persistence capability;
- created/observed timestamps;
- tracking state;
- optional pose and uncertainty;
- lifecycle status and expiry;
- schema version.

A provider identifier is not globally portable. Persistent or shared behavior is supported only when the active provider explicitly guarantees it. Geographic coordinates alone do not provide indoor centimetre-level persistence.

### Device capabilities

Expose discovered capabilities, not guessed device tiers:
- provider availability and version;
- plane detection types;
- depth/occlusion support;
- light estimation;
- persistent anchor support;
- geospatial support;
- camera and rendering constraints;
- permission and service prerequisites.

Capability absence must be explicit. UI must not advertise unsupported functions.

## Coordinate frame rules

Canonical frame vocabulary:
- WGS84 geographic frame;
- local metric/geospatial frame;
- AR session/world frame;
- anchor frame;
- object-local frame;
- camera/device frame.

Every transform identifies source and destination frames, units, axis convention, handedness, timestamp, and uncertainty. Transform composition is allowed only when adjacent frame identifiers match. Reject invalid or non-finite values and zero-length quaternions. Normalize valid quaternions at ingestion.

## Accuracy policy

- Keep the best GPS fix and its reported accuracy; averaging correlated fixes must not manufacture a better accuracy value.
- Apply magnetic declination only when location and model validity are adequate; persist heading reference and model/version/provenance to prevent double correction.
- Treat GPS altitude as untrusted unless vertical accuracy and datum are known and meet a documented use-case threshold.
- Determine on-site eligibility using the existing server-authoritative visibility policy and combined uncertainty; client confidence is not authorization.
- Never silently fall back to demo coordinates for publishable content.
- Do not show precision claims that exceed the input uncertainty or have not been device-measured.

For independent horizontal uncertainties, a provisional combined uncertainty may be calculated as sqrt(a² + b²). Document assumptions; do not apply this formula to correlated or differently defined confidence intervals without conversion.

## Safety and extension boundary

Extensions request capabilities through host APIs. They never receive unrestricted native session control, raw camera streams, unrestricted precise location, or authority to disable safety policy. Spatial safety and backend authorization remain authoritative. If policy state is unavailable or stale for a safety-sensitive action, suppress that action.

## Implementation sequence

### Delivered in this branch

- Added `ARSpatialConfidence` and `ARSpatialQuality` to the existing generic `ar_engine` package.
- The model records provenance, observation time, tracking state, and optional position/orientation uncertainty; it intentionally has no uncalibrated percentage.
- Added a caller-threshold precision-placement gate that fails closed for unknown uncertainty, stale/future observations, non-good quality, or inactive tracking.
- Added serialization and focused unit tests, exported the public API, and documented it in the package README.
- This is a foundational value object only. It is not yet wired to native provider observations, anchor placement, capture metadata, or viewer policy.
- Added `ARCoordinateFrame` and `ARSpatialTransform` to the existing `ar_engine` package. Transforms explicitly identify source/destination frames, metre units, quaternion representation, and observation time.
- Added point/direction mapping, inversion, frame-checked composition, conservative timestamp propagation, serialization guards, and unit tests.
- The transform contract is local rigid-body geometry only; it does not perform WGS84/datum conversion or imply cross-session alignment.
- Added `ARTrackingSnapshot`, normalized lifecycle/reason enums, legacy-state adaptation, timestamp freshness checks, transition detection, and explicit recovery requirements. Recovery requires host-driven anchor revalidation and fresh hit tests; no automatic anchor or gesture restoration occurs.
- Added tri-state `ARFeatureAvailability` so adapter boundaries can distinguish supported, unsupported, and unknown without changing the existing `ARCapabilities` boolean wire contract.
- Added focused lifecycle, serialization, stale/future-frame, recovery, and tri-state tests. Tests are authored; execution remains pending.
- Native ARCore, ARKit, and WebXR event mapping and testkit capability fixtures are not part of this slice and remain required before S2 exit.
- Added `ARAnchorLifecycle` as a versioned provider-scoped reference alongside the legacy `ARAnchor`, with stable application identity, native provider identity, session/frame scope, persistence declaration, lifecycle state, timestamps, optional expiry, pose and confidence evidence.
- Added a fail-closed usability assessment for expiry, lifecycle, provider/session mismatch, tracking freshness, confidence freshness and caller-defined uncertainty limits. Missing uncertainty is never treated as zero.
- Added round-trip and negative-path tests for the anchor lifecycle model. Tests are authored; execution remains pending. No native persistence, adapter mapping or app placement flow is wired yet.

### S0 — Contract and test baseline
1. Inventory existing AR models and public exports in `ar_engine`, `jezaku_ar`, and `ar_engine_testkit`.
2. Map current provider session and anchor lifecycle.
3. Record existing behavior and test commands.
4. Add contract tests before changing behavior.

Exit: no duplicate abstractions; ownership and migration map reviewed.

### S1 — Typed pose and coordinate frames
1. Add or extend typed frame identifiers and pose/transform value objects in the existing core package. **Initial implementation delivered.**
2. Validate finite translations and non-zero finite rotations at boundaries. **Implemented; normalized when applying rotations.**
3. Add tests for unit/frame mismatch, composition, invalid values, and serialization. **Authored; execution pending.**
4. Keep old APIs working through adapters/deprecations. **Existing `ARPose` remains unchanged; adapter integration remains future work.**

Exit: coordinate transformations are explicit and invalid transforms fail closed. Physical provider integration and test execution remain outstanding.

### S2 — Tracking state and capability normalization
1. Normalize provider tracking states and reasons. **Provider-neutral contract and legacy adapter delivered; native provider mapping remains.**
2. Model lifecycle transitions and recovery. **Delivered with explicit anchor/hit-test revalidation requirements.**
3. Discover capabilities from provider/runtime, not device-name heuristics. **Tri-state availability primitive delivered; provider probes remain.**
4. Extend testkit fakes for each state and capability combination. **Pending.**

Exit: app can render honest initializing/limited/lost/relocalizing/unsupported states.

### S3 — Confidence and anchor lifecycle
1. Add explicit uncertainty/provenance representation. **Spatial confidence value object delivered in the earlier slice.**
2. Normalize anchor identity, provider scope, persistence and lifecycle. **Provider-scoped lifecycle contract delivered.**
3. Suppress invalid or stale anchor interactions. **Fail-closed usability assessment delivered as a reusable gate; application/native call-site integration remains.**
4. Add recovery tests and migration adapters. **Anchor negative-path tests authored; integration with tracking recovery and legacy anchor event adapters remains.**

Exit: no false-success anchor state; persistence claims match provider support.

### S4 — Capture accuracy and viewer policy
1. Complete capture metadata B2 synchronization.
2. Implement heading reference/declination policy.
3. Implement altitude quality policy.
4. Integrate combined uncertainty into viewer presentation without duplicating visibility authorization.
5. Export privacy-minimized diagnostics.

Exit: capture/viewer metadata remains consistent and policy behavior is tested.

### S5 — Device validation
Execute `docs/AR_DEVICE_VALIDATION_V1.md` on supported physical devices. Add repeatable reference measurements for heading, position, anchor stability and recovery. Record device, OS, provider, app SHA, environment and results. Do not convert provisional targets into release gates until measured.

## Required test matrix

- frame conversion and transform composition;
- invalid/non-finite input rejection;
- quaternion normalization;
- stale observation handling;
- all tracking transitions including loss/recovery;
- capability absent/unknown/provider error;
- anchor provider mismatch and expired session;
- uncertainty propagation and invalid uncertainty;
- capture metadata serialization and sync round-trip;
- existing frame visibility/radius regression tests;
- lifecycle and permission revocation;
- diagnostics redaction.

## Observability and privacy

Diagnostics may include provider/version, capability flags, state transitions, timing, uncertainty values and opaque correlation IDs. Exact location, camera frames, raw sensor streams, personal identifiers and stable movement histories are excluded by default. Location-bearing diagnostics require explicit purpose and consent, with precision minimization and retention controls.

## Non-goals for this increment

- Replacing ARCore/ARKit SLAM.
- Claiming cross-device anchor portability.
- Introducing a new backend service.
- Rewriting the viewer or frame visibility policy.
- Adding AI scene understanding, shared spatial maps, or marketplace runtime execution before the foundation contracts are stable.

## Definition of done

- Existing package ownership is respected.
- Public contracts are documented and versioned.
- Unit and integration tests cover failure and recovery paths.
- Existing frame capture, sync, visibility, and viewer behavior remain compatible.
- Analyzer and tests pass for changed packages and app.
- Physical-device checks are recorded separately from CI.
- Documentation states exactly what is implemented versus proposed.


### S4 — Capture accuracy and viewer policy (implemented contract slice)

- Added `JejakuSpatialCaptureMetadata` to the existing product integration package `jezaku_ar`; it is not a second capture pipeline.
- Metadata records observation time/source, coordinate frame, optional WGS84 location, horizontal/vertical uncertainty, altitude reference, heading reference, and magnetic-declination correction provenance.
- Latitude/longitude are accepted only as a pair and only in the WGS84 frame. Heading must be normalized. Applied declination requires true-north output plus correction value, model and observation time, preventing an ambiguous second correction.
- Precise coordinates and altitude are omitted from serialization by default; explicit opt-in is required. Uncertainty and provenance can be retained without precise coordinates.
- Snapshot capture accepts optional metadata and carries it through the capture result without changing existing callers.
- Accuracy presentation remains a consumer concern. It may communicate approximate/precise status and uncertainty from evidence, but must not grant visibility, access, publication or placement authorization. Existing frame visibility policy remains the only viewer visibility gate.
- Tests were authored for round-trip, privacy-default serialization, coordinate-frame validation, declination provenance, uncertainty and heading validation. Execution and device validation remain pending.
- Provider sensor acquisition, declination model computation, altitude datum conversion, viewer widgets and backend persistence are explicitly not implemented in this slice.


### S5 — Native provider geospatial diagnostics

- ARCore status now identifies the provider as `arcore` and continues to surface the numeric horizontal, vertical and heading accuracy values already supplied by the native Earth camera pose.
- iOS ARKit now implements the existing `getGeospatialStatus` method-channel route using the current frame's `geoTrackingStatus`. It exposes native state, accuracy category and state reason.
- `ARGeospatialStatus` now carries optional provider identity and provider-native state/accuracy/reason fields. These additions are backward-compatible; absent values remain null.
- ARKit's qualitative accuracy category is not converted to invented numeric uncertainty. Its geospatial pose remains null in this status contract.
- Jezaku placement policy distinguishes localized-but-not-quantified from still-localizing and remains approximate. It does not promote qualitative provider labels to precise placement.
- Dart tests were authored for provider parsing, serialization and fail-closed placement. Native iOS/Android builds, Dart test execution and physical-device validation remain outstanding.
- GPS/compass sensor fusion, altitude datum conversion and numeric ARKit uncertainty calibration remain separate follow-up work.
- Magnetic-declination computation: `ARMagneticDeclinationModel` (offline WMM2025, fail-closed outside its validity window and at high latitudes) is delivered in `ar_engine`; it is not yet wired into capture or the viewer. Which north each platform compass reports is unverified and is device check ACC-08.


### S6 — Sensor fusion, heading and altitude integrity (contract slice)

- Added `ARHeadingObservation` with explicit true/magnetic/grid/unknown north reference, source, timestamp, optional uncertainty and correction provenance.
- Magnetic-to-true conversion is allowed only from a magnetic heading and records the declination model. Unknown reference is not inferred and correction is not applied to an already true/grid heading.
- Added `ARHeadingFusion`, a circular mean that rejects unknown/mixed references, stale/future observations, missing uncertainty, excessive time skew and excessive disagreement. Output uncertainty cannot be smaller than the largest input uncertainty; this is intentionally conservative rather than a statistical-independence claim.
- Added `ARAltitudeObservation` with explicit WGS84 ellipsoid, orthometric mean-sea-level, relative-to-ground or unknown datum. Direct comparison is allowed only for matching known datums; no implicit geoid conversion is attempted.
- Added `ARSensorCalibration` with uncalibrated/calibrating/calibrated/degraded/unknown phases, timestamp and optional expiry. Only fresh calibrated evidence is usable.
- Added deterministic tests for wrap-around headings, reference safety, correction provenance, altitude datum compatibility, calibration expiry, stale/future readings, time skew, disagreement and missing uncertainty.
- This slice adds contracts and helpers only. Native sensor acquisition/fusion, compass reference verification (ACC-08), capture/viewer wiring, geoid model integration, hardware benchmarks and physical-device validation remain outstanding.


### S7 — Native sensor availability diagnostics (contract + platform probe)

- Added `ARDeviceSensorDiagnostics` and typed sensor-kind/availability enums to the existing generic `ar_engine` package. Missing/unsupported fields remain `unknown`.
- Added `ARController.queryDeviceSensorDiagnostics()` so the probe can run before AR session creation; it does not request permissions or start sensor streams.
- Android uses `SensorManager` to enumerate accelerometer, gyroscope, magnetometer, rotation-vector and game-rotation-vector hardware.
- iOS uses Core Motion and Core Location availability APIs for accelerometer, gyroscope, magnetometer, device motion, relative altimeter and heading availability.
- Both adapters intentionally return unknown heading reference and calibration phase. Sensor presence is not evidence of magnetic-vs-true north, live sample quality, calibration, or precision suitability.
- No raw samples, coordinates, sensor vendor/serial identifiers or sensor history are collected. Other platforms use the default unknown response until a native probe exists.
- Added parser/round-trip/unknown-state tests and the physical-device checks SEN-01..05 to `docs/AR_DEVICE_VALIDATION_V1.md`.
- Dart tests, analyzer, Android/iOS native builds and physical-device validation remain pending; no sensor accuracy or heading correction behavior is claimed.

### S8 — Managed live device sensor observations

- Added the provider-neutral ARSensorObservation contract for accelerometer, gyroscope and magnetometer samples, with explicit units, UTC observation time, optional native monotonic timestamp and accuracy state.
- Exposed ARController.onSensorObservation and an EventChannel bridge. Android uses SensorManager; iOS uses Core Motion. Both stream only while subscribed and cap sampling at approximately 30 Hz.
- Native sampling pauses with the AR session and resumes for active listeners. Canceling the EventChannel subscription unregisters/stops native updates.
- Samples are ephemeral: no history buffer, persistence, location, camera frames or sensor identifiers. Unsupported backends inherit an empty stream.
- Added parsing tests for round-trip, invalid units/kinds, non-finite values and unknown accuracy.
- No sensor fusion, axis normalization, orientation/heading derivation, calibration inference, declination correction or capture/viewer integration is included. Physical device validation SEN-06 and ACC-08 remain outstanding. Dart tests/analyzer and native builds must run in CI before merge.


## S8 — Live native sensor stream lifecycle

Delivered in the S8 implementation branch:
- Android and iOS expose ephemeral accelerometer, gyroscope and magnetometer samples through the existing `sensor_observation_stream` EventChannel contract.
- Native sampling is bounded to approximately 30 Hz and begins only when a Dart listener attaches.
- Pause/cancel paths stop native sampling; resume restarts only while a listener remains attached. Queued callbacks are dropped after pause. iOS registers the previously declared sensor EventChannel during plugin setup.
- Samples retain explicit units and provider timestamps; absent iOS monotonic timestamps remain absent rather than being encoded as zero. No sample history, location data or disk persistence is added.

This slice does not infer north reference or calibration, fuse samples into heading/pose, derive confidence, or enable magnetic-to-true correction. ACC-08 physical known-bearing checks remain a prerequisite for any such behavior. Android/iOS builds and physical-device tests must be run before production rollout.
## S9 — Sensor fusion input validation

Added `ARSensorFusionInputAssessment` as a provider-neutral gate over one accelerometer, gyroscope and magnetometer sample window. It rejects missing/duplicate sensor kinds, unit mismatch, non-finite values, future/stale samples, excessive wall-clock skew, missing/negative/excessively skewed native monotonic timestamps, and low/unreliable/unknown magnetometer accuracy. The accepted observations are returned in immutable sensor-kind order.

The gate does not estimate orientation or heading, infer true/magnetic/grid north, infer calibration, compensate magnetic interference, or produce spatial confidence. It intentionally blocks platforms whose magnetometer accuracy is unknown. Native orientation estimation and heading fusion remain gated on device validation of axes, timing, magnetic reference and calibration.


## S10 — Magnetic disturbance screening

The provider-neutral `ARMagneticDisturbanceAssessment` evaluates a short magnetometer window using vector-magnitude range and temporal deviation from its median. It reports nominal, disturbed or unknown, and fails closed for insufficient samples, invalid units/non-finite vectors, future/stale samples, or low/unreliable/unknown magnetometer accuracy. Broad defaults are configurable and require device/environment validation.

This is a magnitude-only screening gate. It does not estimate orientation, heading, inclination, north reference, calibration, hard/soft-iron correction, or spatial confidence. It is not connected to capture, viewer, `ARHeadingFusion`, or placement authorization. A nominal result is not a guarantee of an undisturbed magnetic environment.


## S11 — Gravity-referenced device orientation

Added `ARDeviceOrientationEstimator`, a provider-neutral accelerometer/gyroscope complementary estimator. It establishes tilt only from gravity-like acceleration, integrates gyroscope angular velocity over bounded native monotonic timestamp intervals, and applies low-gain gravity correction only when acceleration magnitude is within a configurable gravity tolerance. The quaternion maps device-local vectors to an arbitrary gravity-aligned world frame; yaw is explicitly unobservable.

Invalid/stale/future samples, unit mismatches, non-finite values, missing/invalid timestamps, excessive sensor skew, timestamp regression, and long integration gaps are rejected or degrade the estimator. It does not integrate across gaps; a gap triggers tilt re-reference and degraded status. No magnetometer, heading, north reference, calibrated uncertainty, pose, or placement authorization is included.



## S12 — Stationary window and gyroscope bias assessment

Added the provider-neutral `ARStationaryAssessment` as a stateless gate over paired accelerometer and gyroscope windows. It validates sample count and pairing, sensor kinds/units, finite values, wall-clock freshness/skew, native monotonic timestamp presence/order/pair skew, gravity-like acceleration magnitude and stability, mean gyro rate, and vector gyro variation around its mean.

Only a window passing every check is classified stationary and exposes its mean gyroscope vector as a candidate zero-rate bias. Moving/unknown windows never expose a candidate. The component does not retain history, persist calibration, correct sensor samples, integrate into S11, report orientation uncertainty, or authorize placement. The candidate is intentionally not automatically applied: device/temperature repeatability and physical acceptance tests SEN-27..32 must precede any calibration lifecycle or correction integration.


## S13 — Gyroscope calibration lifecycle

Added `ARGyroscopeCalibrationLifecycle` and immutable snapshots. Calibration requires multiple fresh stationary-window candidates across a minimum time span, strictly increasing times, bounded gaps, and bounded vector disagreement. The calibrated estimate expires, and is invalidated by explicit interruption, rejected evidence, or detected drift. Consumers must use `snapshotAt(now)` for time-checked usability; `snapshot` is diagnostic only.

The lifecycle is in-memory only. It does not persist or automatically subtract bias, integrate with S11, infer temperature compensation, report orientation uncertainty, or authorize placement. Physical repeatability and temperature/device validation remain prerequisites for any downstream correction.


## S16 — Explicit sensor coordinate normalization

Added `ARSensorCoordinateTransform` as a provider-neutral, rotation-only mapping between explicitly named sensor frames. It validates finite orthonormal right-handed matrices, supports inverse and frame-checked composition, and transforms observations without changing their metadata or units. Reflections, scale/shear, malformed matrices, and mismatched frame composition fail closed.

No native axis convention, display rotation, camera extrinsic, or ARCore/ARKit mapping is assumed or hard-coded. Those mappings must be established from provider documentation and verified on physical devices before adapters supply them. The primitive is not evidence of calibrated sensor-to-camera alignment.
## S17 — Native sensor frame identity and provenance

Extended `ARSensorObservation` with optional `coordinateFrameId`. Android's native SensorEvent stream reports `android.sensor-event.device`; iOS Core Motion reports `ios.core-motion.device`. The Dart model preserves the value in map serialization and treats missing/blank identities as unknown, retaining backward compatibility with older/custom providers.

The IDs are opaque provider-scoped provenance only. They do not assert identical axis directions, handedness, display orientation, or camera alignment. Cross-provider fusion remains prohibited unless a separately verified transform is supplied. This slice does not change sensor values, timestamps, sampling rates, or permission behavior.
## S14 — Orientation quality and heading evidence

The provider-neutral `AROrientationQualityAssessment` keeps estimator quality and heading evidence separate. A fresh gravity-referenced estimator can report only `tiltOnly`; uninitialized, degraded, stale, future-dated, or sensor-input-rejected states fail closed. No numeric uncertainty or `good` orientation grade is inferred from quaternion normalization or sensor availability.

Yaw remains `unobservable` unless a separate, fresh `ARHeadingObservation` has a known reference and explicit uncertainty. Magnetic-north evidence additionally requires a fresh, timestamped nominal magnetic disturbance screen. A heading observation is evidence, not a fused yaw estimate; grid north is not converted to true north. Gyroscope calibration is surfaced diagnostically only and is not subtracted from S11 samples.

S14 does not connect to `ARSpatialConfidence`, capture/viewer authorization, anchor placement, or precision-sensitive operations. Device-specific axis, north-reference, heading-error, and disturbance validation remain prerequisites for any downstream fusion.
The lifecycle is in-memory only. It does not persist or automatically subtract bias, infer temperature compensation, report orientation uncertainty, or authorize placement. S15 adds a separate opt-in pipeline for applying only a fresh, unexpired lifecycle bias during gyro integration. Physical repeatability and temperature/device validation remain prerequisites for any downstream correction.


## S15 — Calibrated orientation pipeline and recovery

Added `ARCalibratedOrientationPipeline` to coordinate the S11 estimator and S13 calibration lifecycle. Stationary-window assessments are supplied explicitly. Each update reads a time-checked lifecycle snapshot; a finite bias is subtracted from the gyro vector only while calibration is calibrated and unexpired. The estimator result records whether bias compensation was actually applied plus the calibration phase/reason. First-frame initialization does not claim compensation because no angular integration occurs.

When calibration is absent, expired, degraded or interrupted, raw gyro integration continues with compensation disabled and explicitly reported. The pipeline's `interrupt()` resets both the estimator's monotonic integration state and calibration lifecycle; call it for pause, stream loss, session replacement or clock reset. Explicit `reset()` clears both to an uncalibrated state.

This applies only a short-term zero-rate bias candidate. It is not full IMU calibration, does not infer temperature behavior, does not fuse heading/yaw, and does not emit statistical uncertainty or authorize precision placement. SEN-45..49 and device/temperature validation are prerequisites before production use.


## S18 — Display orientation provenance contract

Added `ARDisplayOrientationObservation` as an independent, timestamped description of platform display orientation with explicit source and optional display identity. Unknown values remain unknown; freshness checks reject future and stale observations. The contract is provider-neutral and does not modify sensor samples.

No Android/iOS display API is wired into the sensor stream in this slice. In particular, display orientation is not substituted for native sensor-frame identity and no sensor-to-display/camera rotation is inferred. Platform adapters, event-time association, multi-display lifecycle handling, and verified physical axis mappings remain deferred to a device-validated follow-up.


## S19 — Native display orientation adapters

Android SensorEvent callbacks now snapshot the current Activity resource orientation and default display rotation before posting the sensor event. Portrait/landscape classification, raw rotation, display ID and source are retained; unknown Activity/configuration states remain unknown. Generic landscape is used because resource configuration alone does not prove left/right semantics.

iOS Core Motion callbacks snapshot the foreground-active UIWindowScene interface orientation. The adapter reports a concrete orientation only when exactly one foreground-active scene is available; otherwise it emits unknown. The Dart sensor observation carries the nested orientation metadata without modifying sensor vectors or redefining the sensor coordinate frame. No sensor-to-display or sensor-to-camera transform is inferred.


## S20 — Verified sensor-to-display transform profiles

Added `ARVerifiedSensorDisplayTransformProfile` and per-orientation mapping records. A profile binds an explicit platform ID, exact device-model ID, native sensor-frame ID, display-frame ID, orientation adapter source, exact optional display ID, verification timestamp and external evidence reference. Every supplied transform must map the declared sensor frame to the declared display frame; the underlying transform validates a finite, orthonormal, right-handed rotation. Duplicate and unknown orientation entries are rejected.

Resolution requires exact identity matches and a fresh, known, mapped display-orientation observation. No fallback from generic OS family, device family, raw display rotation, or similar model is performed. Applying a resolved transform labels the output with the target display-frame ID and preserves units, accuracy and timestamps. A missing or invalid match returns null rather than using an approximate transform.

The profile records a caller's evidence reference; it is not a centrally audited device database and no production device mapping is included. Camera extrinsics and sensor-to-camera alignment remain separate. SEN-66..69 define the physical basis-vector and lifecycle validation needed before a profile can be enabled for a particular device configuration.

 
## S21 — Verified sensor-to-camera extrinsics

Added `ARVerifiedSensorCameraExtrinsics`, a separate device-specific contract for a rigid mapping from a native sensor frame to an exact camera/lens frame. It requires platform and exact device-model identity, native sensor-frame ID, camera ID, physical lens/module ID, calibration method, evidence reference, calibration timestamp, explicit validity deadline and an `ARSpatialTransform`. The transform's source/destination frame IDs must match the profile, and its quaternion must be finite and unit length.

Resolution requires exact identity matches, finite sample values, a calibration timestamp that is not in the future, a calibration age within the caller's maximum, and a current validity window. No default or family-level camera mapping is selected. Vector observations use rotation only; point mapping applies both rotation and metre-valued translation.

This is an extrinsics contract, not a camera calibration solver. Intrinsics, distortion, rolling shutter, optical/IMU time synchronization and production device profiles are not included. The evidence reference is an external caller-supplied record, not engine-audited proof. SEN-70..73 define physical validation before any profile is used in a live AR path.


## S22 — verified camera intrinsics and lens distortion

S22 adds `ARCameraIntrinsics`, `ARCameraLensDistortion`, `ARCameraImageGeometry` and `ARVerifiedCameraIntrinsics`. The contract binds pixel focal lengths/principal point and optional Brown–Conrady radial/tangential distortion to exact sensor dimensions, crop rectangle, output dimensions and caller-versioned image pipeline identity. Profile resolution requires exact platform/device/camera/camera-frame/lens/image-geometry matches, current calibration validity, maximum calibration age and caller-supplied RMS/maximum reprojection-error limits. Projection uses +X right, +Y down, +Z forward and rejects non-finite or behind-camera points. This is not a calibration solver; no target detection, coefficient estimation, production profile or physical accuracy is claimed. Intrinsics remain separate from S21 sensor-to-camera extrinsics. See `docs/AR_CAMERA_INTRINSICS_CALIBRATION_V1.md` and SEN-74..78.


## S23 — camera calibration capture and validation pipeline

S23 adds immutable `ARCalibrationCaptureSession` and `ARCalibrationFrameEvidence` provenance for exact platform/device/camera/camera-frame/lens and image pipeline; per-frame quality gates via `ARCalibrationCapturePolicy`; solver-supplied per-frame residual summaries; aggregate weighted RMS and maximum-error validation; and `ARCalibrationProfileReview` to separate approval from validation. The report requires completed capture, minimum accepted frames, complete one-to-one residual evidence, valid calibration time and configured reprojection thresholds. An accepted report is explicitly pending human review. This is a contract only: image capture, target detection, pixel-derived quality metrics, solver execution, digest verification, reviewer authentication and publication authorization are not implemented. See `docs/AR_CAMERA_CALIBRATION_CAPTURE_V1.md` and SEN-79..83.


## S24 — calibration profile registry and runtime resolver

S24 adds `ARCalibrationProfileRegistry`, versioned `ARCalibrationProfileRecord` and exact `ARCalibrationDeviceIdentity` contracts. A bundle binds S21 sensor-to-camera extrinsics and S22 camera intrinsics to one platform/device/camera/lens/sensor-frame/camera-frame identity and one calibration validity interval. Registration requires an accepted S23 validation report and human approval whose profile digest and validation session match exactly. Activation and revocation produce actor/time/reason lifecycle events in the in-memory reference registry.

Runtime resolution returns both calibration components atomically. It requires one exact active candidate, exact image geometry/pipeline, matching sensor sample frame, current validity, maximum calibration age and reprojection thresholds. Missing, mismatched, expired, revoked, or ambiguous profiles fail closed; no closest/newest/family fallback exists. The profile expiry deadline is exclusive.

The registry is not a production registry service: its state and event list are in memory and are not tamper-evident. The host/backend must implement durable persistence, authentication and authorization, immutable audit storage, concurrent update semantics, signed distribution and revocation propagation. No production device profiles or physical accuracy are claimed. See `docs/AR_CALIBRATION_PROFILE_REGISTRY_V1.md` and SEN-84..90.


## S25 — trusted calibration distribution service

S25 adds a durable Quarkus service in `Backend/camera` for publishing, resolving and revoking signed calibration packages. Publication requires an Ed25519 publisher signature over the SHA-256 digest of the exact UTF-8 package payload and a separate trusted reviewer signature over an attestation binding the complete device/camera/frame/image identity, validity interval, digest, S23 validation session and reviewer decision. Empty trust stores fail closed. The raw signed payload is stored as TEXT so database normalization cannot invalidate signatures.

The service uses PostgreSQL/Flyway, service-only scopes (`camera:calibration-registry-publish` and `camera:calibration-registry-read`), a partial unique index enforcing one active package per exact identity, bounded max-age resolution, signed revocation and append-only lifecycle events protected against ordinary UPDATE/DELETE. Publish/revoke and audit writes share JTA transactions. It does not select approximate profiles.

The reviewer attestation is a trusted approval assertion; the service does not rerun S23 calibration or authenticate the human reviewer independently of the configured reviewer key. The payload schema is opaque beyond JSON object and digest checks; S24 clients and the trusted review pipeline remain responsible for semantic S21/S22 validation. No key material, marketplace, CDN, offline cache, revocation push, physical profiles or accuracy claims are included. See `docs/AR_CALIBRATION_TRUSTED_DISTRIBUTION_V1.md` and SEN-91..97.


## S26 — calibration revocation synchronization and runtime trust

S26 adds a global monotonically ordered PostgreSQL event cursor and authenticated `/camera/calibration-profiles/sync` pagination. Registry events retain their publisher signatures; revocation signatures now bind profile ID, version, lowercase evidence digest, reason and authenticated service actor using the V2 attestation. Sequence values may have gaps after rolled-back transactions and are not timestamps.

The engine exports an immutable `ARCalibrationRevocationLedger` and a verifier interface. The ledger verifies all events before advancing the cursor, tracks digest-bound revocation tombstones, and evaluates maximum offline age and clock rollback. Hosts must persist ledger snapshots atomically and provide a concrete Ed25519 verifier. No secure-storage adapter, key-rotation manifest, signed feed checkpoint or automatic resolver/cache integration is included yet. See `docs/AR_CALIBRATION_REVOCATION_SYNC_V1.md` and SEN-98..102.


## S26b — calibration signing-key lifecycle

S26b adds a signed trust-manifest contract with generation and time anti-rollback, deterministic canonicalization, publisher/reviewer key-purpose separation, active/retiring/revoked states and emergency compromise rejection. The trust-aware registry event verifier checks key lifecycle and manifest freshness before delegating to the host cryptographic verifier. The offline root remains pinned out-of-band; it cannot be replaced by a manifest it signs. See `docs/AR_CALIBRATION_TRUST_KEY_LIFECYCLE_V1.md` and SEN-103..108.


## S26d — Calibration trust-manifest distribution

The camera backend now exposes an append-only registry for S26b canonical trust manifests. A dedicated publisher service scope controls writes; existing calibration registry read scope controls exact-generation and latest reads. The service validates envelope/header consistency, key-row shape/order, bounded payload size and strictly increasing generations under a PostgreSQL advisory lock. It stores the exact canonical payload and detached signature. The offline root remains external: clients must verify the signature against their independently pinned root before applying the manifest. This endpoint does not rotate roots, provide client secure storage or automatically gate S24 profile caches. See [S26d registry specification](AR_CALIBRATION_TRUST_MANIFEST_REGISTRY_V1.md).


## S26e — Runtime calibration profile trust gate

S26e adds ARTrustedCalibrationProfileResolver, a fail-closed decorator over the S24 registry. It verifies publisher signatures over raw SHA-256 digest bytes and reviewer signatures over the exact UTF-8 S25 attestation payload, checks distinct publisher/reviewer key purposes and S26b key lifecycle policy, then checks S26c revocation state. Hosts must ensure all precision-sensitive callers use this decorator; direct registry calls bypass trust enforcement. The Ed25519 primitive remains injected and must be backed by a vetted implementation with Java/Dart interoperability vectors. See docs/AR_CALIBRATION_PROFILE_RUNTIME_TRUST_GATE_V1.md.


## S26f — Concrete Ed25519 calibration proof verification

S26f adds `ARCryptographyEd25519Verifier` using the Dart `cryptography` package and changes the S26e profile trust resolver to asynchronous verification. Publisher proofs are checked over raw SHA-256 digest bytes and reviewer proofs over exact UTF-8 S25 attestation bytes. RFC 8032 known-answer, tampering and malformed-input tests cover the primitive. Hosts must extract raw Ed25519 public-key bytes from authenticated S25 X.509 SubjectPublicKeyInfo trust keys. The S26b offline-root manifest verifier remains host-supplied; S26f does not close that separate trust-root boundary. See [S26f verification contract](AR_CALIBRATION_ED25519_VERIFICATION_V1.md).


The S26e resolver includes strict extraction of raw Ed25519 key bytes from the exact S25 44-byte X.509 SubjectPublicKeyInfo DER encoding; unsupported DER layouts fail closed. Trust in the manifest/key still comes from S26b policy, not from this decoder.


## S26i — Atomic root-transition runtime

S26i extends the S26c durable runtime snapshot to include active and emergency-recovery root anchors, root-transition generation, trust-manifest state and the complete revocation ledger under one compare-and-swap revision. Root rotation and emergency recovery are verified through the S26h lifecycle and become active in memory only after the full snapshot commits. Updates are serialized within a runtime instance and still rely on host-store CAS across instances.

After a root transition, the old manifest remains retained but is no longer trusted for the active root. Profile trust and revocation-page application fail closed until a higher-generation manifest signed by the new root is verified and committed. Restore permits a previously committed active-root change only with the original independently provisioned recovery anchor and nonzero transition generation. Production anti-rollback, authenticated secure persistence and cross-process transaction guarantees remain host responsibilities. See [S26i atomic root runtime](AR_CALIBRATION_ROOT_ATOMIC_RUNTIME_V1.md) and SEN-121..125.


## S26j — Calibration runtime access enforcement

S26j adds `ARCalibrationRuntimeAccess` as the supported precision-sensitive entry point over the S24 exact-identity registry, S26e signature/proof gate and S26i atomic trust runtime. It returns a short-lived lease bound to one trust revision, verifies the publisher/reviewer key policy and signatures, reconstructs and compares the exact S25 reviewer attestation from profile metadata, applies the digest-bound revocation gate, and rejects trust-state changes during asynchronous verification. `ARTrustedCalibrationProfileCache` stores request providers rather than resolved calibration values and re-runs verification on each read. The low-level registry resolver is deprecated but remains callable for compatibility; host consumers must migrate and audit all caches/bypass paths. See [S26j access enforcement](AR_CALIBRATION_RUNTIME_ACCESS_ENFORCEMENT_V1.md) and SEN-126..130.


Lease consumers must call `ARCalibrationRuntimeAccess.revalidate` with a fresh request immediately before applying calibration. `lease.isCurrentAt` is a fast trust-state check and does not independently query the mutable in-memory S24 registry. The resolver bounds request/current-clock skew to five seconds and checks calibration validity against its current clock.


## S26k — S25 Java/Dart signature interoperability

S26k adds a shared golden fixture verified by the Java camera backend and Dart ar_engine. Both runtimes hash the exact UTF-8 profile payload and verify the publisher signature over raw SHA-256 digest bytes, then reconstruct and verify the exact 17-field reviewer attestation. The fixture exercises S25 SPKI extraction and whole-second, millisecond and microsecond canonical timestamp forms.

Because Java Instant supports nanoseconds and Dart DateTime supports microseconds, backend publication now rejects calibratedAt, validUntil or reviewedAt values with non-zero sub-microsecond precision. Dart also rejects non-canonical or lossy Java timestamp strings rather than silently truncating them. See docs/AR_CALIBRATION_S25_INTEROPERABILITY_V1.md and SEN-131..135.

The golden fixture uses test-only keys and is not a production trust root. S26k does not complete app-wide migration: precision-sensitive hosts must audit every consumer/cache, use ARCalibrationRuntimeAccess, retain revision-bound leases, and revalidate immediately before applying calibration. The raw low-level S24 resolver remains callable for compatibility.
