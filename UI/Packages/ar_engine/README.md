# ar_engine

**ar_engine** is the generic Flutter AR runtime package in this repository. It owns the shared session/controller contract, platform bridge, scene primitives, spatial math, and reusable scene helpers. Its public API is product-neutral: no Jejaku memory, account, social, or backend domain model.

This README describes checked-in behavior, not a target-platform roadmap. Plugin registration does not imply equivalent AR fidelity on every target.

## Responsibility and non-goals

**Owns:** session creation/reconfiguration/pause/resume/disposal; capability reporting; camera, plane, anchor, light and hit-test contracts; generic nodes/materials/model descriptors; scene management, animation, physics, measurement, gestures and spatial helpers; generic geospatial/cloud-anchor contracts; snapshots, recording orchestration, diagnostics and health monitoring.

**Does not own:** product-specific memory/geotagging (that belongs in **jezaku_ar**); model download/cache directory policy or retention (that belongs in **ar_model_cache**); backend persistence, user authorization, privacy policy or permission prompts; or a guarantee that every target has physical-camera world tracking.

## Public API

Import the supported barrel:

~~~dart
import 'package:ar_engine/ar_engine.dart';
~~~

The **lib/ar_engine.dart** barrel exports these areas:

| Area | Principal public types |
|---|---|
| Session | **ARWidget**, **ARController**, **ARResolvedSession**, **ARSessionConfig**, **ARCapabilities**, **ARSessionConfigResolution**, **ARSessionFeature** |
| Health/diagnostics | **ARSessionHealthSnapshot**, **ARSessionHealthAssessment**, **ARSessionHealthMonitor**, **ARRuntimeDiagnostics**, **ARDeviceSensorDiagnostics**, diagnostics timeline/report types |
| Spatial quality | **ARSpatialConfidence** and **ARSpatialQuality**; uncertainty/provenance metadata and a caller-threshold, fail-closed placement gate |
| Sensor input validation | **ARSensorObservation**, **ARSensorCoordinateTransform**, **ARSensorFusionInputAssessment**, and **ARStationaryAssessment**; timestamp/unit/freshness gates, short-window stationarity screening and candidate gyro-bias evidence |
| Magnetic disturbance | **ARMagneticDisturbanceAssessment**; bounded magnitude-range and temporal-stability screening with explicit unknown/disturbed outcomes, not a compass or calibration solution |
| Tracking lifecycle | **ARTrackingSnapshot**, **ARTrackingPhase**, **ARTrackingTransition**, **ARTrackingRecovery**; normalized provider-neutral state and explicit recovery gates |
| Scene data | **ARNode**, **ARModelAsset**, **ARModelAssetValidationReport**, **ARAnchor**, **ARPlane**, **ARCamera**, **ARHitTestResult**, **ARLight** |
| Scene orchestration | **ARSceneManager**, **ARSceneEntity** |
| Math | **ARVector3**, **ARQuaternion**, **ARMatrix4**, **ARPose** |
| Spatial systems | **ARGeospatialAnchor**, **ARGeoOrigin**, **ARGeospatialProjector**, **ARGeospatialStatus**, **ARVpsAvailability**, **ARCloudAnchorManager** |
| Scene/spatial systems | **ARAnimationPlayer**, **ARPhysicsWorld**, **ARMeasurement**, **ARRay**, **ARGestureHandler**, **ARImageTracker**, **ARPortal**, **ARPortalManager**, **AROcclusionManager**, **ARDepthFrame**, **ARBodyTracker**, **AREnvironmentProbe**, **ARLODManager**, **ARSpatialAudioManager** |
| Debug/utilities | **ARDebugOverlay**, **ARMiniMap**, **ARPerformanceProfiler**, **ARNodeBuilder**, **ARSceneSerializer** |
| Capture | **ARScreenRecorder**, **ARRecordingConfig**, **ARRecordingResult**, **ARRecordingState** |
| Platform/errors | **ArEnginePlatform**, **ArEngineMethodChannel**, and the **AR*Exception** types |

**lib/ar_engine_web.dart** is the registered web plugin entrypoint, not the application import barrel.

## Dependencies and package relationships

The package depends on Flutter, **plugin_platform_interface**, **web**, **flutter_web_plugins**, **collection**, **meta**, and **mime**. It does not depend on **ar_model_cache**, **ar_engine_testkit**, or **jezaku_ar**.

~~~text
ar_engine_testkit ──test-only──> ar_engine
ar_model_cache ────────────────> ar_engine
jezaku_ar ─────────────────────> ar_engine + ar_model_cache
UI/jezaku ─────────────────────> ar_engine + ar_model_cache + jezaku_ar
~~~

Keep product semantics above this package. **ARModelAsset** is a generic descriptor; it does not make the engine responsible for fetching or retaining bytes.

## Implemented platform support

The Flutter plugin manifest registers Android, iOS, Web, macOS and Windows. There is no Linux plugin registration or **linux/** implementation.

| Target | Checked-in implementation | Capability and fidelity notes |
|---|---|---|
| Android | ARCore plugin; minimum SDK 24; ARCore dependency 1.44.0 | Native session, camera/plane/anchor streams, hit testing, image tracking, light estimates, snapshots, and MediaCodec/MediaMuxer video encoding. Scene depth and geospatial support are queried per device/session. Human occlusion and body tracking are reported false. Cloud anchors use ARCore but require **cloudAnchorsEnabled**, valid Cloud Anchors API credentials/configuration, and network access. |
| iOS | ARKit plugin; minimum iOS 14 | Native world tracking, planes, hit tests, image tracking and light estimates. Scene depth, person occlusion, body tracking and GeoTracking depend on device/OS support. Snapshots and AVAssetWriter video encoding are implemented. **supportsCloudAnchors** is explicitly false; there is no ARKit cloud-anchor bridge. |
| Web | WebXR **immersive-ar** backend using WebGL2 | Requires browser/device WebXR immersive AR and WebGL2, normally in a secure context. **hit-test** and **local-floor** are requested as required features; plane detection, light estimation and anchors are optional. The current capability map is coarse: it derives world tracking, plane detection, hit testing, light estimation and snapshot support from `immersive-ar` availability rather than independently probing each optional feature. Plane detection and light estimation may still be unavailable. The session requests `hit-test` and `local-floor` as required features, so `isARSupported()` alone does not guarantee that session creation will succeed. No geospatial anchors, cloud anchors, depth, body tracking or native video encoder. Model rendering can use optional Three.js globals/loaders; they are not bundled as a guaranteed renderer. |
| macOS | AppKit view and AVFoundation webcam capture; minimum macOS 10.15 | Webcam frames are real when camera access is granted, but world pose, plane, hit-test and light-estimate data are synthetic/demo values. The backend reports several base capabilities true but is not spatially accurate visual odometry. Snapshot and AVAssetWriter video paths exist. Geospatial, cloud anchors, depth, body tracking and image tracking are false. |
| Windows | Windows plugin and pixel-buffer texture target | Experimental synthetic demo, not physical AR: the frame loop generates a gradient, pose uses sinusoidal drift, and the renderer is a minimal software wireframe renderer. The plugin does not implement camera/plane/anchor/light EventChannel streams or a native capability map. **isARSupported** returns true unconditionally, so the inherited capability map is optimistic. Do not ship as production camera/world tracking. |
| Linux | Not registered | No Linux plugin implementation. A Linux conditional include in Windows C++ source does not constitute a Linux target. |

### Host application requirements

The package does not expose a Dart permission API or permission-rationale UI. Permission behavior differs by adapter; the host app remains responsible for explaining access, supplying platform configuration, handling revocation, and deciding when to retry or reconfigure:

- Android: the plugin manifest contributes **CAMERA** permission and optional ARCore feature metadata, but does not declare location permissions. During `initSession`, the native adapter calls `Activity.requestPermissions` for a missing camera permission and then returns **CAMERA_PERMISSION_DENIED** for that attempt; retry session creation after the user grants it. If geospatial mode was requested without fine/coarse location permission, the adapter requests location permission but disables geospatial for that session. Declare **ACCESS_FINE_LOCATION** and/or **ACCESS_COARSE_LOCATION** in the host manifest when using GeoTracking, then reconfigure or recreate the session after authorization if native geospatial tracking is required. Cloud Anchors need network and the configured ARCore credential (documented manifest key: **com.google.android.ar.API_KEY**).
- iOS: provide **NSCameraUsageDescription** for the ARKit camera prompt. GeoTracking also requires Core Location usage configuration and authorization; the package does not implement a `CLLocationManager` permission flow. Handle ARKit GeoTracking availability/localization state.
- macOS: provide **NSCameraUsageDescription** for AVFoundation webcam access; the operating system handles the camera authorization prompt.
- Web: serve from a secure origin and check browser/device WebXR availability.

The manifest and Info.plist in **UI/jezaku/** are app-specific examples, not automatic configuration for every consumer.

## Lifecycle and resource ownership

- **ARWidget** creates and owns its **ARController**, observes app lifecycle, pauses while inactive/paused, attempts resume (recreating after failure), and disposes the controller when removed.
- With **ARController.create** or **createResolved**, the caller owns the controller and must call **dispose()**. **ARResolvedSession.dispose()** delegates to it.
- Treat Android camera/ARCore as one active session per Flutter engine; do not mount competing viewers.
- **ARSceneManager** owns animation/physics subsystems and stream subscriptions. Prefer **await scene.close()**; **dispose()** schedules close without awaiting it. **close()** does not remove native nodes/anchors, so call **clearAll()** first when those resources should be removed.
- **ARScreenRecorder** owns timers, captured frames and broadcast streams; dispose it after stop/cancel.
- **ARCloudAnchorManager** owns its operation state/streams, not the controller. Dispose manager and controller separately.
- Web reconfiguration ends and restarts the WebXR session.

## Capability checks and fallback behavior

Use **ARController.queryCapabilities()**, **ARController.createResolved(config)**, or **ARWidget(resolveConfigAgainstCapabilities: true)** to filter optional features before session creation. **ARWidget.resolveConfigAgainstCapabilities** defaults to **false**; otherwise the requested config is passed to the backend and unsupported native options can fail during initialization/reconfiguration.

- Android/iOS geospatial tracking is native only when device/platform support and session configuration allow it. The platform interface has a local WGS84-to-session projection fallback. It is tied to the current AR origin, not VPS localization or a globally stable anchor.
- **sampleDepth** returns **null** when depth is unsupported, disabled or unavailable in the current frame.
- Native Cloud Anchor hosting/resolving is currently Android ARCore only. iOS reports unsupported. When the platform returns **null**, generic **ARCloudAnchorManager** simulates a generated local ID and identity-pose resolution after a delay. This is demo/test behavior, not a cloud service or shared cross-device map; never persist it as a real Cloud Anchor.
- Native video encoding exists on Android MediaCodec/MediaMuxer and iOS/macOS AVAssetWriter. Web and Windows have no native encoder. The Dart fallback captures frames but returns a placeholder path, not a playable MP4/MOV. **ARRecordingResult.succeeded** alone does not prove a real file when fallback was used.
- Native encoders write video only. **includeAudio** is not an implemented audio track; **includeUIOverlay** does not capture arbitrary Flutter widgets. Supply a custom **ARRecordingFrameSource** for composited frames. Android writes MP4; iOS/macOS accept MP4 or MOV. **exportGIF** is a placeholder returning the latest JPEG, not an animated GIF.
- Recording buffers frames in memory until encoding. Bound recording duration and move valid temporary/cache output to app-owned durable storage if it must survive cache cleanup.

The default **ArEnginePlatform.getCapabilities()** fallback is derived only from **isARSupported()** and marks several optional features supported. It is not a reliable optional-feature probe. Production backends should override capability discovery; this is especially important for Windows.

## Exported helpers that are still scaffolds

The following public APIs have useful Dart-side state and lifecycle behavior, but their advertised native/rendering effects are not implemented yet:

- **ARPortalManager** creates an anchor, frame node and inner-world nodes, then animates the frame. Current native renderers do not consume its `portalId`/`portalRole` metadata for stencil clipping or inner-world compositing, so this is not yet a functional portal window.
- **AREnvironmentProbe** owns scheduling and result streams and can sample the controller's light-estimate stream. Its current capture path uses fixed sky/ground fallback colors and returns `cubeFaces: null`; native cubemap or spherical-harmonics capture is not wired.
- **ARSpatialAudioManager** tracks sources and computes attenuation, Doppler pitch and stereo pan. Its command/update bridge is stubbed; `play()` and `playOneShot()` do not currently produce audio output.

Treat these as API scaffolds/algorithm helpers, not production portal rendering, image-based lighting or spatial audio playback.

## Errors and failure modes

Session creation can throw **ARNotSupportedException**, **ARCameraPermissionException**, or **ARSessionInitException**. Native calls can surface **PlatformException** with backend codes. Invalid coordinates/configuration can throw **ArgumentError** or **RangeError**; use after disposal and invalid recorder/scene state can throw **StateError**. Cloud-anchor and recording operations can return **null** when unsupported or when no frame/result is available. Do not treat null, simulated fallback and native failure as equivalent.

## Minimal controller/scene example

~~~dart
import 'package:ar_engine/ar_engine.dart';

Future<void> placeDemoEntity() async {
  final session = await ARController.createResolved(
    const ARSessionConfig(detectHorizontalPlanes: true),
  );
  final scene = ARSceneManager(session.controller);

  try {
    final hits = await session.controller.hitTest(0.5, 0.5);
    if (hits.isNotEmpty) {
      final entity = await scene.placeEntity(
        node: const ARNode(
          id: 'demo-box',
          primitiveShape: ARPrimitiveShape.cube,
          scale: ARVector3(0.1, 0.1, 0.1),
        ),
        at: hits.first,
      );
      scene.spin(entity.id);
    }
  } finally {
    await scene.clearAll();
    await scene.close();
    await session.dispose();
  }
}
~~~

For widget-driven apps, use **ARWidget** and retain its callback controller only while mounted; do not dispose a controller that **ARWidget** owns.

## Tests and known gaps

There are 28 **\*_test.dart** files under **test/**. They cover controller lifecycle/caches, capability/config resolution, fake method-channel behavior, widget lifecycle, diagnostics/health, geospatial fallback, cloud-anchor manager behavior, recording orchestration and generic scene helpers.

These are Dart/Flutter tests using fakes. No native device integration suites prove ARCore/ARKit tracking, WebXR browser/device behavior, camera permission flows, or macOS/Windows preview fidelity. Hardware/browser validation remains necessary.

## Metadata and maintenance notes

- **pubspec.yaml** still describes desktop as webcam plus visual odometry and points homepage/repository/issue URLs at **yourorg**; those metadata claims are stale.
- The iOS podspec version is **0.1.0**, while Dart package version is **0.4.0**.
- Windows is registered but synthetic; Linux is not registered.
- Generated Gradle/cache artifacts are present under the Android package directory. Review tracking/ignore rules separately; they are not part of this documentation update.

See the [UI package catalog](../../docs/package-catalog.md).


## Spatial confidence contract

`ARSpatialConfidence` records quality state, observation time, source provenance,
tracking state, and optional horizontal/vertical/heading uncertainty. Unknown
uncertainty remains null; it is never interpreted as zero error. The model does
not expose an uncalibrated percentage.

Use `supportsPrecisionSensitivePlacement` only with thresholds chosen and
documented by the consuming use case. It returns false when quality is not good,
tracking is not active, an observation is stale or from the future, or any
required uncertainty is missing or exceeds its threshold. This is metadata and
a local safety gate; it does not grant authorization or replace backend
visibility/safety policy.


## Coordinate frames and spatial transforms

`ARSpatialTransform` maps points from an explicitly named source frame into
an explicitly named destination frame. Translation is expressed in metres;
rotation uses a normalized quaternion in `x,y,z,w` representation. Serialized
transforms include unit and rotation-representation markers so incompatible
payloads are rejected rather than silently reinterpreted.

Compose transforms using `aToB.then(bToC)`; adjacent frame identifiers must
match. The composed timestamp is the older observation timestamp, ensuring
composition cannot appear fresher than its stalest input. Use `inverse` to
reverse a mapping. Frame identifiers are producer-scoped strings and should
include a session/provider namespace where needed.

This contract is a rigid local-frame transform. It does not itself convert
WGS84 latitude/longitude/altitude, perform datum conversion, or assert that two
independent AR sessions share a common world frame. Those conversions require
an explicit, validated adapter and uncertainty model.


## Normalized tracking lifecycle

ARTrackingSnapshot is an additive provider-neutral lifecycle contract. It preserves the existing ARTrackingState camera/plane wire format while normalizing richer states such as lost tracking, relocalization, unavailable hardware and provider errors. Unknown serialized states fail closed to unavailable/unknown; opaque provider reason codes are retained for diagnostics.

Use ARTrackingSnapshot.fromLegacy(...) to adapt existing camera tracking events. Native ARCore, ARKit and WebXR adapters still need to map their own provider callbacks into this contract; this Dart model does not claim those native mappings have been wired.

A transition back to tracking after any degraded/unavailable state produces an ARTrackingRecovery requiring anchor revalidation and fresh hit tests. The engine does not automatically revive anchors, restore manipulation gestures or resume placement. The host must explicitly complete each required check and apply its own user-confirmation policy.

ARFeatureAvailability adds a tri-state representation for capability normalization: supported, unsupported or unknown. Existing ARCapabilities booleans and platform payloads are unchanged for backward compatibility. When an adapter cannot independently probe an optional feature, it should report unknown at its adapter boundary rather than infer support from general AR availability.


## Provider-scoped anchor lifecycle

ARAnchorLifecycle adds a versioned reference around the existing ARAnchor model without changing its native event or serialization contract. It separates the stable application ID from the provider-scoped native anchor ID, and records provider, originating session, coordinate frame, persistence scope, lifecycle status, observation/creation times, optional expiry, pose and spatial-confidence evidence.

Persistence scope is a declaration of provider capability, not a portability guarantee. A provider anchor ID must never be treated as globally unique or portable without a provider-supported shared-cloud/geospatial contract. Session-only anchors are rejected when assessed against a different expected session.

Use assessUsability(...) before precision-sensitive interaction. It fails closed for expired or inactive anchors, provider/session mismatch, lost or stale tracking, missing/stale confidence, unknown uncertainty, or uncertainty above caller-supplied limits. Thresholds are use-case policy; this value object does not replace backend visibility/authorization. No native adapter, persistent store, or app placement flow is wired by this model yet.


## Native geospatial status diagnostics (S5)

`ARController.getGeospatialStatus()` returns provider identity and provider-native diagnostics through `ARGeospatialStatus`.

- **ARCore** identifies itself as `arcore` and retains its native `Earth.cameraGeospatialPose` numeric horizontal, vertical and heading accuracy estimates.
- **ARKit** identifies itself as `arkit` and exposes `ARFrame.geoTrackingStatus` state, qualitative accuracy category and state reason. The ARKit path intentionally leaves `pose` null: it does not synthesize numeric metre/degree uncertainty from a qualitative category.
- `provider`, `nativeState`, `nativeAccuracy` and `nativeReason` are optional for backward compatibility. Unknown/missing fields remain unknown.

Consumers must not compare provider accuracy labels as if they were equivalent numeric thresholds. A localized ARKit session with a qualitative accuracy band is useful status, but it does not satisfy numeric precision-sensitive placement policy by itself.

## Magnetic declination (WMM 2025)

`ARMagneticDeclinationModel.wmm2025.estimate(latitude:, longitude:, at:)` returns an `ARMagneticDeclination` computed offline from the NOAA/BGS World Magnetic Model 2025 coefficients bundled in `lib/src/geospatial/ar_wmm2025_coefficients.dart`.

- `degrees` is the angle from true north to magnetic north, positive east: `true heading = magnetic heading + declination` (`toTrueHeading` / `toMagneticHeading` wrap into [0, 360)).
- The result carries its provenance (`model`, `modelEpoch`, `decimalYear`), the horizontal field intensity, a model uncertainty in degrees (WMM2025 error model; it does **not** include the phone's compass error) and a quality zone. Only `nominal` (H ≥ 6000 nT) is `isUsable`; `caution` and `blackout` (high latitudes) are reported but must not be applied to a heading.
- It fails closed: the method returns `null` outside the model's 2025.0–2030.0 validity window, for non-finite or out-of-range input, and within 0.1° of a geographic pole. A caller must then keep the heading uncorrected and record that.
- The model is not wired into capture or the viewer yet. It does not know which north a platform compass reports; that is a per-platform fact to verify on devices (see `docs/AR_PLACEMENT_ACCURACY.md`, ACC-08) before any heading is corrected. Never apply it to a heading whose reference is unknown or already true north.
- Replacing the model (for example when 2030 arrives) means regenerating the coefficient file and updating `ARMagneticDeclinationModel`; tests compare against values produced by an independent implementation (`pygeomag`) from the same coefficient file.



## Vertical placement policy

`ARVerticalPlacementPolicy.resolve(anchorAltitudeMeters:, anchorAccuracyMeters:, viewerAltitudeMeters:, viewerAccuracyMeters:)` decides how much of a GPS height difference to believe, as an `ARVerticalPlacement`.

- GPS height is commonly several times worse than the horizontal fix, so two heights taken on different days or phones differ by their combined error even for an object at the viewer's level. The policy removes the part of the difference that is within `deadZoneSigmas` (default 1) times the combined error `sqrt(a² + b²)` and keeps the rest: `offsetMeters` is never larger than `rawOffsetMeters` and never of the opposite sign. A frame a floor up stays above; a frame at the same level sits at the viewer's level.
- An accuracy that is missing, not finite or not positive counts as not reported and is replaced by `unknownAccuracyMeters` (default 10 m); reported values are floored at `minimumAccuracyMeters` (0.5 m). These defaults are guesses until the device checks (ACC-04) give measured numbers.
- A height that is not finite, or exactly 0.0 with no reported accuracy (what platforms report when they have no height), is not known: `heightKnown` is false, the offset is 0 (object at the viewer's level) and the quality is `unreliable`.
- `quality` follows the combined error: `trusted` up to 3 m, `rough` up to 10 m, `unreliable` above (thresholds are constructor parameters).
- Heights are compared as given. The policy does not convert datums (ellipsoid vs sea level); both heights should come from the same kind of fix on the same platform.
- It is pure maths. It does not read sensors and nothing in the engine applies it by itself; `jezaku_ar` can apply it in its projector (opt-in).

## Sensor fusion, heading reference and altitude datum (S6)

`ARHeadingObservation` carries a normalized heading, explicit north reference
(true, magnetic, grid or unknown), source, UTC observation time, optional
uncertainty and optional declination-model provenance. Unknown reference is
never guessed. `toTrueNorth` accepts only a magnetic observation and records
the model used; it does not correct true/grid/unknown headings or apply a
correction twice.

`ARHeadingFusion` is a conservative circular mean for synchronized observations
that already share a known reference. It rejects stale/future readings, mixed
references, missing uncertainty, excessive timestamp skew and excessive
disagreement. Its reported uncertainty is never smaller than the largest input
uncertainty; it does not claim sensor independence or create accuracy by
averaging.

`ARAltitudeObservation` records altitude in metres with an explicit datum
(WGS84 ellipsoid, orthometric mean sea level, relative to ground or unknown),
source, timestamp and independent vertical uncertainty. Direct comparison is
allowed only for matching known datums. No geoid conversion or fallback datum
is inferred.

`ARSensorCalibration` represents calibration lifecycle and optional expiry.
Only fresh, explicitly calibrated evidence is usable. These are provider-neutral
contracts and deterministic helpers; they are not yet wired to platform sensor
streams or Jejaku capture/viewer flows. In particular, platform compass north
reference remains subject to device check ACC-08 before production correction.


## Native device sensor diagnostics (S7)

`ARController.queryDeviceSensorDiagnostics()` reads a one-shot, privacy-minimized
hardware/API availability snapshot without creating an AR session or starting
sensor streams. The snapshot reports only known sensor-family availability,
provider and observation time. Missing fields remain `unknown`.

- Android enumerates accelerometer, gyroscope, magnetometer, rotation-vector
  and game-rotation-vector hardware through `SensorManager`.
- iOS queries Core Motion availability for accelerometer, gyroscope,
  magnetometer, device motion and relative altimeter, plus Core Location's
  heading availability.
- Platform adapters deliberately report `headingReference: unknown` and
  `calibrationPhase: unknown`. Hardware presence does not reveal which north a
  compass reading uses, whether samples are flowing, or whether the sensor is
  calibrated. Those require separate measurement/device validation.
- The probe does not request location permission, collect location, start a
  sensor stream, or retain a sensor history. Android sensor details such as
  vendor, serial, resolution and raw readings are not exported.
- Other backends inherit an all-unknown result until they implement a native
  probe. Availability is not an AR capability or a precision-placement grant.

## Live device sensor observations (S8)

ARController.onSensorObservation exposes ephemeral accelerometer, gyroscope and magnetometer samples on Android and iOS.

- Samples carry a UTC observation timestamp, the native monotonic timestamp when available, explicit vector units and provider-reported accuracy where meaningful.
- Accelerometer values are expressed in m/s², gyroscope values in rad/s and magnetometer values in µT. No implicit axis remapping, orientation fusion, heading conversion or calibration inference is performed.
- Native sampling is capped at approximately 30 Hz and starts only while the EventChannel has a listener. Cancel the subscription when finished; pausing the AR session also pauses native sampling and resume restarts it for active listeners.
- Samples are streamed, not buffered or persisted. The API does not collect location, camera frames or sensor identifiers.
- Other backends inherit an empty stream until they implement the contract. Sensor stream presence does not imply a verified north reference or precision-grade evidence.

The caller owns its stream subscription. Do not retain raw sensor history by default. ACC-08 remains a physical-device validation requirement before using magnetic observations for true-north correction.


## Live device sensor observations (S8)

The Android and iOS adapters expose ephemeral accelerometer, gyroscope, and magnetometer observations on the  `onSensorObservation` stream. Native sampling is bounded to approximately 30 Hz and starts only while a Dart listener is attached. The stream is paused with the AR session, resumed only when a listener remains attached, and stopped on subscription cancellation or plugin teardown. Queued Android callbacks and Core Motion callbacks are discarded after pause/cancel. The engine does not retain samples or write them to disk.

Values carry explicit units, wall-clock observation time, optional native monotonic timestamp, and platform accuracy only where the provider exposes it. iOS accelerometer values are converted from g to m/s²; gyroscope values remain rad/s and magnetometer values remain µT. Unknown accuracy stays unknown. These raw observations are not fused into a heading, do not establish true-north reference, and must not be used as placement-confidence evidence by themselves.

The iOS event channel is registered explicitly during plugin setup. Web, desktop and older/custom platform interfaces continue to return an empty stream unless they implement the contract. Physical-device validation is required for sampling behavior, lifecycle interruption and sensor axis/reference conventions.
## Sensor fusion input validation

`ARSensorFusionInputAssessment.assess` validates a single accelerometer, gyroscope and magnetometer sample window before downstream algorithms may consume it. It checks required sensor kinds, duplicate samples, explicit units, finite values, wall-clock freshness, wall-clock skew, native monotonic timestamp presence/skew, and magnetometer accuracy. Defaults fail closed when native timestamps are missing or magnetometer accuracy is unknown/low/unreliable. The accepted observation list is immutable.

This is not an orientation or heading estimator. It does not infer north reference, calibration, sensor bias, gravity separation, magnetic interference, or spatial confidence. In particular, platforms that report unknown magnetometer accuracy remain ineligible for this strict input gate until device-specific validation or a separately justified policy exists.


## Magnetic disturbance screening (S10)

`ARMagneticDisturbanceAssessment.assess` screens a short window of magnetometer samples using vector-magnitude range and deviation from the window median. It requires fresh, finite µT samples and medium/high reported magnetometer accuracy. It returns **nominal**, **disturbed**, or **unknown**, with a reason and measured median/deviation where available.

The default 15–90 µT field-magnitude interval and 8 µT / 25% deviation limits are broad screening defaults, not a calibrated geomagnetic model or universal device threshold. Consumers must tune and validate limits against the target device and environment. A nominal result means only that this limited magnitude screen passed; it does not prove the environment is magnetically clean.

The assessment deliberately ignores vector direction because device rotation changes sensor-frame components. It does not estimate heading or inclination, identify north reference, infer calibration, estimate hard/soft-iron bias, fuse gyroscope/accelerometer data, or produce orientation/pose/spatial confidence. Do not enable magnetic-to-true correction or precision placement from this result alone.


## Gravity-referenced device orientation (S11)

`ARDeviceOrientationEstimator` provides a small, stateful complementary estimator using accelerometer and gyroscope observations only. It initializes tilt from a gravity-like accelerometer sample, integrates gyroscope angular velocity using native monotonic timestamps, and applies a configurable gravity correction only while acceleration magnitude is close to standard gravity.

The returned quaternion maps device-local vectors into an arbitrary gravity-aligned world frame. **Yaw is unobservable**: this API does not provide compass heading, true north, geospatial orientation, or a complete AHRS solution. It does not use magnetometer input, infer calibration, or produce a statistically calibrated uncertainty value.

The estimator rejects invalid units, non-finite/stale/future samples, missing or invalid native timestamps, excessive sensor skew, timestamp regression, and long integration gaps. A long gap re-references tilt and reports degraded state rather than integrating across missing data. Call `reset()` after a sensor/session lifecycle discontinuity when the caller cannot guarantee timestamp continuity.

This is a provider-neutral algorithm layer only. Native stream acquisition, coordinate-axis verification, device calibration, uncertainty calibration, heading fusion, capture/viewer wiring, and placement authorization remain separate work and require physical-device validation.


## Stationary window and gyro bias assessment (S12)

`ARStationaryAssessment.assess` evaluates paired, time-aligned accelerometer and gyroscope windows. It requires fresh finite samples, explicit units, strictly increasing native monotonic timestamps, bounded pair/wall-clock skew, gravity-like and stable acceleration magnitude, low mean gyro rate and low gyro-rate variation.

A stationary result exposes the mean gyro vector as a **candidate zero-rate bias** for that window. Moving or unknown windows never expose a bias candidate. The assessment is stateless: it does not retain samples, persist calibration, modify sensor readings, feed the orientation estimator, or claim a calibrated uncertainty. Thresholds are configurable screening defaults and require device-specific validation. A stationary classification is evidence for a short window only; it is not proof that the device is physically motionless under every possible motion profile.


## Gyroscope calibration lifecycle (S13)

`ARGyroscopeCalibrationLifecycle` accumulates independent `ARStationaryAssessment` windows in memory. Calibration requires a configurable minimum number of windows over a minimum elapsed span, strictly increasing observation times, bounded inter-window gaps, fresh assessment evidence, and consistent candidate bias vectors. A successful calibration exposes an immutable bias estimate with a finite validity period.

Use `snapshotAt(now)` when checking whether calibration is still usable; it expires the calibration at its deadline. The plain `snapshot` getter is for diagnostics and does not advance time. Pause/session replacement/sensor loss should call `interrupt()`; explicit reset is also available. Rejected windows, inconsistent candidates and detected post-calibration drift invalidate the calibration.

This is an in-memory lifecycle helper, not a complete hardware calibration system. It does not persist bias, infer temperature compensation, alter sensor observations, feed the S11 estimator, or claim calibrated orientation uncertainty. Thresholds and expiry defaults require per-device and temperature validation before production use.


## Explicit sensor coordinate transforms (S16)

`ARSensorCoordinateTransform` maps a vector between caller-named sensor frames using a finite, orthonormal, right-handed 3×3 rotation matrix. It validates the matrix, supports inverse and frame-checked composition, and can map an `ARSensorObservation` while preserving its kind, unit, accuracy, wall-clock observation time, and native monotonic timestamp.

The engine intentionally supplies no Android, iOS, camera, or display-orientation default. A host/provider adapter must establish and physically verify the exact source and target conventions before constructing a transform. This rotation-only primitive does not convert units, change timestamps, correct sensor bias, infer screen rotation, or claim sensor-to-camera alignment. Reflections and scale/shear matrices are rejected.
## Native sensor frame identity (S17)

Android sensor events include the opaque frame ID `android.sensor-event.device`; iOS Core Motion samples include `ios.core-motion.device`. `ARSensorObservation.coordinateFrameId` carries this provider-scoped identity through the Dart event bridge and serialization. Older/custom providers may omit it, in which case the frame remains unknown.

These identifiers are provenance labels, not axis-convention specifications. They do not encode handedness, positive-axis directions, display rotation, camera extrinsics, or a transform between Android and iOS. Consumers must not compare or fuse samples across frame IDs without an explicit, independently verified `ARSensorCoordinateTransform`. No screen orientation or camera alignment is inferred by this slice.
## Orientation quality assessment (S14)

`AROrientationQualityAssessment.assess` summarizes a fresh `ARDeviceOrientationEstimate` as **unavailable**, **degraded**, or **tiltOnly**. It deliberately has no numeric confidence score and never labels the gravity/gyro-only quaternion as a full orientation or true-north solution. Stale/future estimates, degraded estimator state, or a rejected optional sensor-fusion input keep the result degraded.

Yaw is reported separately as **unobservable** unless a distinct `ARHeadingObservation` has a known north reference, fresh timestamp and explicit uncertainty. This is heading evidence only; it is not fused into the estimator quaternion. Magnetic-north evidence additionally requires a nominal magnetic magnitude screen. Unknown, stale, future-dated, or disturbed magnetic assessments fail closed; each disturbance result carries its assessment timestamp. Grid north remains grid north; no implicit grid convergence or magnetic declination is applied.

The optional gyro calibration snapshot is diagnostic only. S14 does not imply that its bias has been applied to S11. No S14 result is wired to `ARSpatialConfidence`, viewer visibility, placement authorization, or precision-sensitive operations. All thresholds and evidence sources still require physical-device validation.
This is an in-memory lifecycle helper, not a complete hardware calibration system. The lifecycle alone does not persist bias, infer temperature compensation, alter sensor observations, feed the S11 estimator, or claim calibrated orientation uncertainty. S15 adds a separate opt-in pipeline that applies the bias only from a fresh, unexpired snapshot. Thresholds and expiry defaults require per-device and temperature validation before production use.


## Calibrated orientation pipeline (S15)

`ARCalibratedOrientationPipeline` coordinates stationary-window calibration with the S11 tilt estimator. Feed accepted `ARStationaryAssessment` windows through `observeStationaryWindow`; each `update` obtains a time-checked `snapshotAt(now)` and applies the calibrated three-axis gyro bias only while the lifecycle reports a non-expired calibrated snapshot with a finite bias. Estimate results expose whether compensation was actually applied and the calibration phase/reason used. Initialization does not count as bias-compensated integration.

Without usable calibration the estimator continues with raw gyro samples and reports compensation as false. Expiry disables compensation at the deadline. Call `interrupt()` on pause, sensor loss, session replacement or clock reset; it resets both estimator integration state and calibration evidence. `reset()` explicitly clears both.

This is still a short-term zero-rate bias correction, not full IMU calibration: no scale/misalignment correction, temperature model, accelerometer calibration, magnetometer fusion, yaw solution, uncertainty estimate, or placement authorization is added. Physical device and temperature validation is required before production enablement.


## Display orientation provenance (S18)

`ARDisplayOrientationObservation` represents a timestamped platform-reported display orientation (`portrait`, `portraitUpsideDown`, generic `landscape`, `landscapeLeft`, `landscapeRight`, or `unknown`) with adapter source and optional display identity. Its freshness check rejects future-dated and stale observations.

This is metadata only. It is not part of the sensor's native coordinate-frame identity, does not rotate sensor vectors, and does not establish sensor-to-display or sensor-to-camera alignment. The core package intentionally ships no guessed Android/iOS mapping. Native adapters and any derived transform remain deferred until platform lifecycle semantics and device-specific axis conventions are verified.


### Native display orientation association (S19)

Native Android and iOS sensor callbacks now attach a display-orientation snapshot to each emitted sensor sample. Android records the active Activity's resource orientation (portrait/landscape/unknown), raw `Display.rotation` value, display ID and source. iOS records the sole foreground-active `UIWindowScene.interfaceOrientation`; when scene selection is ambiguous or unavailable, orientation remains unknown. The Dart sensor model preserves this nested metadata and raw platform value.

The snapshot is taken in the native sensor callback before event delivery is posted, and it never rotates or changes sensor vectors. Android reports generic landscape because resource configuration does not establish left/right semantics; raw rotation is retained instead of guessed. iOS maps the platform's explicit interface-orientation enum. Multi-window/display ambiguity fails closed. Physical lifecycle and axis-mapping validation remain required.


## Verified sensor-to-display transforms (S20)

`ARVerifiedSensorDisplayTransformProfile` holds explicit per-device mappings from one native sensor frame to one named display frame. Each mapping reuses the rotation primitive's finite, orthonormal, right-handed matrix validation. A profile requires exact platform, device-model, sensor-frame, orientation-source and display identity, plus an evidence reference and verification timestamp.

Resolve/apply is fail-closed: missing or mismatched identity, unknown/unmapped orientation, stale/future orientation metadata, or a frame mismatch returns no transform. The resulting observation is labelled with the target display frame while preserving sensor kind, units, accuracy, sample time and native monotonic timestamp.

The profile is an explicit record of caller-supplied verification, not an engine-certified or automatically selected device database. Do not use a profile until its basis-vector fixture has been physically checked on that exact device/OS/provider/display configuration. Android generic landscape and raw rotation values are not enough to infer left/right. No camera extrinsics, screen-to-camera alignment, cross-device equivalence or production profile is supplied by this slice.

 
## Verified sensor-to-camera extrinsics (S21)

`ARVerifiedSensorCameraExtrinsics` represents a rigid transform from an exact native sensor frame to an exact camera frame. It is deliberately independent of display orientation and sensor-to-display profiles. The profile binds platform, exact device model, sensor-frame ID, camera ID, physical lens/module ID, calibration method, evidence reference, calibration time and an explicit validity deadline.

The transform uses the existing `ARSpatialTransform` contract: quaternion rotation and metre-valued translation. Resolution fails closed for any identity mismatch, non-finite sample, future calibration, expired validity window or calibration older than the caller's maximum age. No default camera, lens, device family or transform is selected.

Sensor observations are vectors (acceleration, angular velocity or magnetic field), so `transformObservationDirection` applies rotation only and preserves units, accuracy and timestamps. Translation is applied only by the explicit `transformPoint` API. This distinction prevents camera-origin translation from being incorrectly added to sensor vectors.

This contract does not implement camera intrinsics, distortion correction, rolling-shutter timing, optical-to-IMU synchronization or a calibration solver. The evidence reference is caller supplied and not independently audited. No production device extrinsics are included; physical calibration and validation are required for each camera/lens configuration.


## Camera calibration contracts (S21–S22)

`ARVerifiedSensorCameraExtrinsics` binds sensor-to-camera rigid transforms to an exact device, camera, camera coordinate frame and lens. `ARVerifiedCameraIntrinsics` separately binds focal lengths, principal point and Brown–Conrady lens distortion to exact image dimensions and crop/scale pipeline provenance. Intrinsics resolution also checks calibration age, validity and caller-defined reprojection-error thresholds. These are calibration contracts and projection utilities, not calibration solvers or production device profiles. See [the S22 calibration contract](../../../docs/AR_CAMERA_INTRINSICS_CALIBRATION_V1.md).


## Camera calibration capture and validation (S23)

The engine exports `ARCalibrationCaptureSession`, `ARCalibrationFrameEvidence`, `ARCalibrationCapturePolicy`, `ARCalibrationFrameResidual`, `ARCalibrationValidationPolicy`, `ARCalibrationValidationReport` and `ARCalibrationProfileReview`. These provider-neutral contracts bind capture evidence to exact camera/image geometry, gate per-frame quality, validate solver-provided reprojection summaries and keep human approval separate from mathematical validation. They do not acquire images, detect targets, run a calibration solver, verify stored image digests or provide access control. See [S23 capture and validation](../../../docs/AR_CAMERA_CALIBRATION_CAPTURE_V1.md).


## Calibration profile registry and runtime resolution (S24)

`ARCalibrationProfileRegistry` is the provider-neutral in-memory reference implementation for versioned camera calibration bundles. A record binds exact platform/device/camera/lens/sensor-frame/camera-frame identity, S22 intrinsics, S21 extrinsics, the S23 validation report, human review and one evidence digest. Registration, activation and revocation carry actor/time/reason metadata; expiry is evaluated at resolution time.

`resolve` returns intrinsics and extrinsics together from exactly one active profile version. It rejects absent or ambiguous matches, identity/frame/image-pipeline mismatch, future/stale/expired calibration, and caller-defined reprojection limits. It never selects a nearby model, camera family, lens, frame prefix or newest candidate. Revoked entries are immediately excluded. Expiration is a runtime decision, not a mutation of stored state.

This registry is an in-memory contract/reference, not a remote marketplace or secure audit service. The host/backend must provide durable storage, authentication/authorization, tamper-evident audit, distribution/signing, revocation propagation and concurrency controls. No production device profile is bundled. See [S24 registry and resolver](../../../docs/AR_CALIBRATION_PROFILE_REGISTRY_V1.md).


## Calibration revocation ledger (S26)

The engine exports `ARCalibrationRevocationLedger`, ordered sync page/event contracts and an injected `ARCalibrationRegistryEventVerifier`. The immutable ledger validates page ordering, verifies every event before advancing its cursor, and stores profile/version/digest-bound revocation tombstones. Its runtime trust decision rejects revoked packages, digest conflicts, missing/stale synchronization and local clock rollback.

The verifier is an interface, not a built-in Ed25519 implementation. The host must inject a real verifier using independently managed trust roots and atomically persist the ledger snapshot and cursor in secure storage. Hosts must call the trust gate before using cached calibration; this slice does not automatically wire the gate into the S24 resolver or implement durable cache storage. See [S26 revocation synchronization](../../../docs/AR_CALIBRATION_REVOCATION_SYNC_V1.md).


## Calibration signing-key lifecycle (S26b)

`ARCalibrationTrustRootStore` applies root-signed, monotonically versioned trust manifests. Publisher and reviewer keys have separate purposes and active/retiring/revoked lifecycle states. Retirement permits only signatures created before the cutoff; emergency revocation rejects all signatures from that key immediately. `ARCalibrationTrustAwareRegistryEventVerifier` combines this policy with the host's concrete event-signature verifier before S26 ledger advancement.

The offline manifest-signing root is pinned out-of-band and cannot be self-rotated by a manifest. Hosts must persist manifest generation and the full key set atomically with the revocation ledger using rollback-resistant secure storage. No Ed25519 implementation, backend manifest endpoint or secure-storage adapter is bundled. See [S26b trust-key lifecycle](../../../docs/AR_CALIBRATION_TRUST_KEY_LIFECYCLE_V1.md).


## Atomic calibration trust runtime (S26c)

`ARCalibrationTrustRuntime` coordinates the S26b trust-root store and S26 revocation ledger through one immutable snapshot. The host-provided `ARCalibrationTrustRuntimeStore` must atomically compare-and-swap the complete manifest/key set, cursor and tombstones. The runtime publishes updates in memory only after durable commit succeeds, and restore must complete before trust updates or profile use. This is a persistence contract, not a secure-storage adapter; the host must provide authenticated, rollback-resistant storage and call the profile trust gate before serving cached calibration. Backend manifest distribution, concrete Ed25519 verification and automatic S24 cache interception remain separate. See [S26c runtime persistence](../../../docs/AR_CALIBRATION_TRUST_RUNTIME_V1.md).


## Calibration trust enforcement (S26e)

Use ARTrustedCalibrationProfileResolver for precision-sensitive calibration resolution. It wraps S24 exact matching with publisher/reviewer signature verification, S26b key lifecycle checks and S26c revocation evaluation. Direct calls to ARCalibrationProfileRegistry.resolve bypass these controls. Hosts must supply a vetted Ed25519 verifier and immutable per-version signature proof; see docs/AR_CALIBRATION_PROFILE_RUNTIME_TRUST_GATE_V1.md.


## Concrete Ed25519 proof verification (S26f)

`ARCryptographyEd25519Verifier` provides asynchronous Ed25519 verification using the `cryptography` package. `ARTrustedCalibrationProfileResolver.resolve` is asynchronous and awaits publisher and reviewer verification before applying the revocation gate. Publisher signatures cover the raw 32-byte SHA-256 digest; reviewer signatures cover exact UTF-8 canonical attestation bytes. The verifier accepts raw 32-byte Ed25519 public keys, so the host must extract those from the S25 X.509 SubjectPublicKeyInfo trust-root representation after authenticating the manifest. S26b offline-root manifest verification remains a separate host boundary. See [S26f verification contract](../../../docs/AR_CALIBRATION_ED25519_VERIFICATION_V1.md).


The resolver also decodes the exact S25 44-byte Ed25519 SubjectPublicKeyInfo DER form to its raw 32-byte key, with strict prefix validation; it does not accept arbitrary ASN.1 variants. Hosts remain responsible for authenticating the manifest and key lifecycle before this decoding step.


## Atomic calibration root runtime (S26i)

ARCalibrationTrustRuntimeSnapshot now persists the active and recovery root anchors, root generation, trust-manifest key set and complete revocation ledger under one revision. rotateRoot and recoverRoot verify S26h authorizations and publish the new root only after the host's full-snapshot compare-and-swap commit succeeds. A failed commit leaves all in-memory trust state unchanged.

After rotation, the old manifest cannot authorize registry events or profile use. A higher-generation manifest signed by the new root must be verified and committed before trust resumes. Restore and all trust updates share the runtime serialization boundary; cross-process safety still depends on the host store's atomic CAS, authenticated serialization and anti-rollback guarantees. See [S26i atomic root runtime](../../../docs/AR_CALIBRATION_ROOT_ATOMIC_RUNTIME_V1.md).


## Calibration runtime access enforcement (S26j)

Precision-sensitive consumers should use `ARCalibrationRuntimeAccess.resolve` and retain the returned `ARTrustedCalibrationLease`. The lease is bound to the atomic trust revision and rechecks root/manifest, publisher/reviewer key lifecycle, profile validity and revocation before use. The trusted resolver reconstructs the S25 reviewer attestation from the exact selected profile and rejects mismatched signed payloads. `ARTrustedCalibrationProfileCache` stores request providers and performs a fresh trusted resolution on every read; it never returns a stale cached calibration object. The raw `ARCalibrationProfileRegistry.resolve` remains available only for compatibility and is deprecated as an untrusted low-level selector. See [S26j access enforcement](../../../docs/AR_CALIBRATION_RUNTIME_ACCESS_ENFORCEMENT_V1.md).


A lease's `isCurrentAt` method is a fast trust-state check, not a replacement for checking the mutable S24 registry. Call `ARCalibrationRuntimeAccess.revalidate` with a fresh request immediately before applying the calibration; this reruns exact profile selection, signatures and revocation policy. The resolver also rejects non-UTC or materially skewed request clocks and rechecks profile validity against its current clock.


## S25 Java/Dart signature interoperability (S26k)

The shared S25 golden fixture is verified by both the Java camera backend and Dart ar_engine: publisher signatures cover raw SHA-256 digest bytes and reviewer signatures cover the exact UTF-8 17-field attestation. Dart validates exact SPKI extraction and rejects Java timestamp strings that cannot be represented without loss. The backend now rejects sub-microsecond timestamp values before signing. See docs/AR_CALIBRATION_S25_INTEROPERABILITY_V1.md.

This does not finish host consumer migration. Use ARCalibrationRuntimeAccess, retain a revision-bound lease, and call revalidate with a fresh request immediately before applying calibration. Audit and remove direct low-level registry bypasses in the host app.
