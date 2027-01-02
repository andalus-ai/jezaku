# UI Reusable Package Catalog

This catalog records the package boundaries and **currently verified implementation** under **UI/Packages/**. Package manifests, exported barrels, source and tests are authoritative; roadmap language is not a statement of shipped behavior.

## Current dependency graph

The checked-in manifests and **UI/jezaku/pubspec.yaml** show these direct relationships:

~~~text
UI/jezaku --runtime--> ar_engine, ar_model_cache, jezaku_ar
UI/jezaku --runtime--> jezaku_ds (external git dependency, pinned; see design-system-adoption.md)
UI/jezaku --dev-----> ar_engine_testkit

jezaku_ar --runtime--> ar_engine, ar_model_cache
jezaku_ar --dev-----> ar_engine_testkit

ar_model_cache -----> ar_engine
ar_engine_testkit --> ar_engine
~~~

**ar_engine_testkit** is not a production dependency. There are no circular package dependencies. The app directly depends on the engine and cache as well as the Jejaku integration package.

## Package responsibilities and public surfaces

| Package | Verified responsibility | Main exported API | Test files |
|---|---|---|---:|
| [ar_engine README](../Packages/ar_engine/README.md) | Generic Flutter AR session/platform contract, scene graph, spatial primitives, native sensor availability diagnostics, and capture orchestration | **ARController**, **ARWidget**, **ARSessionConfig**, **ARCapabilities**, **ARSceneManager**, **ARNode**, **ARDeviceSensorDiagnostics**, **ARSensorCoordinateTransform**, **ARVerifiedSensorDisplayTransformProfile**, **ARStationaryAssessment**, **ARGyroscopeCalibrationLifecycle**, **AROrientationQualityAssessment**, geospatial/cloud/recording/diagnostic types | 32 |
| [ar_engine README](../Packages/ar_engine/README.md) | Generic Flutter AR session/platform contract, scene graph, spatial primitives, native sensor availability diagnostics, and capture orchestration | **ARController**, **ARWidget**, **ARSessionConfig**, **ARCapabilities**, **ARSceneManager**, **ARNode**, **ARDeviceSensorDiagnostics**, **ARStationaryAssessment**, **ARGyroscopeCalibrationLifecycle**, **ARCalibratedOrientationPipeline**, geospatial/cloud/recording/diagnostic types | 32 |
| [ar_engine_testkit README](../Packages/ar_engine_testkit/README.md) | In-memory platform fake and install/restore harness for tests | **TestArEnginePlatform**, **ArEngineTestHarness**, **testCamera()** | 1 |
| [ar_model_cache README](../Packages/ar_model_cache/README.md) | Local/network model asset staging, cache freshness, metadata, integrity inspection/repair and retention | **ARModelAssetCache**, fetcher contracts, cache results/status, freshness/prune/integrity types | 1 |
| [jezaku_ar README](../Packages/jezaku_ar/README.md) | Jejaku memory/geospatial AR integration, memory nodes, placement quality, capture wrapper and cloud-anchor record mapping | **JejakuARCapabilities**, **JejakuGeoAnchor**, **JejakuMemoryARScene**, model preflight, placement/capture/cloud record types | 8 |

## Boundary audit

### ar_engine: generic runtime boundary

The public barrel is product-neutral. It exports generic session, scene, model descriptor, spatial, geospatial, cloud-anchor, capture, diagnostics and platform abstractions. It does not import **jezaku_ar** or **ar_model_cache**. Product memory IDs, privacy metadata, social workflows and backend persistence remain outside the engine.

**Boundary is sound at the Dart package dependency level.** The main gap is platform fidelity: the package registers Android, iOS, Web, macOS and Windows, but these are not equivalent implementations. Android uses ARCore; iOS uses ARKit; Web uses WebXR. macOS has real AVFoundation webcam input but synthetic world pose/plane/hit-test/light data. Windows generates synthetic frames/pose and lacks EventChannel streams and a native capability map; its **isARSupported** value and inherited capability fallback are optimistic. Linux is not registered. See the package README for the feature matrix.

Two public abstractions need particular care:

- **ARCloudAnchorManager** simulates hosting/resolving when the platform returns **null**. The generated ID and identity-pose resolution are not shared or durable cloud anchors. Native cloud hosting is currently Android ARCore only; iOS explicitly reports unsupported.
- **ARScreenRecorder** has native video encoding on Android/iOS/macOS. Its Dart fallback is a frame-capture placeholder with a synthetic path, not playable video. **exportGIF** returns a JPEG frame; audio and automatic Flutter-widget overlay capture are not implemented by the native encoders.

The default **ArEnginePlatform.getCapabilities()** fallback is based only on **isARSupported()** and sets optional flags such as image tracking, light estimation and snapshot capture. It is not a trustworthy optional-feature probe. The WebXR adapter also uses `isSessionSupported('immersive-ar')` as a coarse proxy for optional plane-detection and light-estimation support; those features are requested as optional WebXR features and are not independently verified by its capability map. Production backends should provide an explicit capability map.

The exported **ARPortalManager**, **AREnvironmentProbe** and **ARSpatialAudioManager** APIs are still Dart-side scaffolds: native stencil clipping, cubemap/spherical-harmonics capture and audio playback are not implemented by the current renderers/platform adapters. Their lifecycle and algorithm helpers should not be interpreted as end-to-end rendering/audio capabilities.

### ar_engine_testkit: test-only boundary

The package is marked **publish_to: none**, depends only on **ar_engine**, and is a dev dependency of the app and **jezaku_ar**. It installs a process-global platform fake, records calls, emits fake streams, gates async operations and injects errors. It has no native implementation and does not emulate physical AR. Tests must dispose controllers and restore the global platform in teardown; **restore()** alone does not close fake streams.

### ar_model_cache: asset-policy boundary

The cache depends only on **ar_engine** to reuse **ARModelAsset** and its validation/render-profile types. It owns filesystem copies, manifests, network freshness/revalidation, stale-cache-on-error results, integrity inspection/manifest repair, temporary-file cleanup and caller-driven pruning. It does not render or load Flutter asset bundles: **flutterAsset** and **bundle** descriptors pass through unchanged.

The implementation imports **dart:io**, so this package is not Web compatible. Its caller owns the supplied cache directory; **clear()** recursively deletes that directory. **isResolved** reports cache operation status, not **validationReport.isValid**. FNV-1a 64-bit fingerprints are cache-consistency metadata, not cryptographic verification. There is no automatic prune quota or default auth/retry policy.

### jezaku_ar: product integration boundary

This package correctly holds Jejaku-specific memory identity, title/caption/private metadata, photo-frame presentation, memory-node construction, geospatial projection, placement-quality assessment and cloud-anchor record mapping. It depends downward on **ar_engine** and **ar_model_cache**; the testkit is dev-only. It does not persist cloud-anchor records or enforce privacy/access control.

**jezaku_ar** inherits the cache's **dart:io** limitation, so it cannot currently be built for Flutter Web. Its own SDK constraint says **>=3.3.0**, but runtime dependencies require **>=3.4.0**; the effective minimum is 3.4.0. Native geospatial placement is attempted where supported; the current scene implementation catches any native geospatial error and falls back to local projection without exposing the caught error as a structured placement failure. Its cloud manager returns **null** for unsupported native cloud anchors rather than using the engine's synthetic cloud manager.

## Platform support summary

| Package | Android | iOS | Web | macOS | Windows | Linux |
|---|---|---|---|---|---|---|
| **ar_engine** | ARCore native | ARKit native | WebXR | Webcam + synthetic world state | Synthetic demo only | Not registered |
| **ar_engine_testkit** | Dart tests | Dart tests | Not a browser/native adapter | Dart tests | Dart tests | Dart tests |
| **ar_model_cache** | Filesystem | Filesystem | Unsupported (**dart:io**) | Filesystem | Filesystem | Filesystem |
| **jezaku_ar** | Engine + cache; ARCore Geo/Cloud where supported | Engine + cache; ARKit Geo where supported; no Cloud Anchors | Unsupported through cache dependency | Engine preview + cache | Engine demo + cache | Not a supported engine target |

Platform labels describe source-level compatibility/capability only. They are not a claim that hardware/browser integration has been validated.

## Documentation and metadata findings

The package READMEs and this catalog now distinguish shipped behavior from platform targets and fallback paths. Remaining repository findings are deliberately not changed in this documentation-only update:

1. **ar_engine/pubspec.yaml** still says “production-grade” and describes desktop as webcam plus visual odometry; its homepage/repository/issue URLs still point at **yourorg**.
2. **ar_engine/ios/ar_engine.podspec** says version **0.1.0** while package **pubspec.yaml** says **0.4.0**; the podspec homepage/author are also placeholders.
3. **jezaku_ar/pubspec.yaml** declares Dart **>=3.3.0**, below the **>=3.4.0** constraints of **ar_engine** and **ar_model_cache**.
4. Android's native Cloud Anchor adapter clamps TTL to 1–365 days, while **JejakuMemoryCloudAnchorManager** accepts zero and serializes it as no expiry.
5. **ARRecordingConfig.includeAudio** and **includeUIOverlay** are public options without a verified native audio-track or automatic Flutter-overlay implementation. Dart recording fallback and GIF export are placeholders, as documented above.
6. **JejakuGeoAnchor.isPrivate** is scene metadata/presentation data, not an authorization boundary. The app/backend must filter and protect private coordinates and content.
7. The repository tree contains generated Gradle/cache artifacts under **UI/Packages/ar_engine/android/**; review tracking and ignore rules separately.

## Validation and test coverage

Source-level inspection covered each package's **pubspec.yaml**, public barrel, implementation files, tests and README. Test inventory is 28 files for **ar_engine**, one for **ar_engine_testkit**, one for **ar_model_cache**, and eight for **jezaku_ar**.

The suites cover controller/widget lifecycle and capability resolution; fake-platform gates and cleanup; cache source handling, conditional revalidation, stale fallback, concurrency, integrity and pruning; and Jejaku memory scene, geospatial projection, placement quality, capture, cloud-record and model-preflight behavior.

This audit did not run **dart format**, **flutter analyze**, **flutter test**, Web builds, native builds, or hardware/browser checks. No test or device validation is claimed as passed.


### S4 spatial capture metadata addition

The `jezaku_ar` package exports `JejakuSpatialCaptureMetadata` for capture-time coordinate frame, uncertainty, altitude datum, heading reference and magnetic-declination provenance. Exact coordinates and altitude are excluded by default from serialized metadata; callers must explicitly opt in. This is a product-level capture contract, not a sensor acquisition or authorization API.


### S22 camera intrinsics and distortion

`ar_engine` exports `ARCameraIntrinsics`, `ARCameraLensDistortion`, `ARCameraImageGeometry` and `ARVerifiedCameraIntrinsics` for exact camera/lens and processed-image geometry calibration contracts. These are separate from S21 extrinsics and do not implement a calibration solver. Physical validation is tracked in `docs/AR_CAMERA_INTRINSICS_CALIBRATION_V1.md`.


### S23 camera calibration capture and validation

`ar_engine` exports capture-session and frame-evidence provenance, caller-defined image quality gates, solver residual summaries, fail-closed aggregate validation and an explicit human-review decision contract. This does not implement capture adapters, target detection, solver execution, digest verification or publication authorization. See `docs/AR_CAMERA_CALIBRATION_CAPTURE_V1.md`.


### S24 calibration profile registry and resolver

`ar_engine` exports `ARCalibrationProfileRegistry`, versioned `ARCalibrationProfileRecord`, exact `ARCalibrationDeviceIdentity`, lifecycle events and an atomic resolver for approved S21/S22 bundles. Resolution requires exact device/camera/lens/sensor-frame/camera-frame and image-pipeline identity, S23 digest-bound approval, current validity and reprojection gates. Ambiguous active exact matches fail closed. This is an in-memory reference implementation; durable storage, authentication, tamper-evident audit and marketplace distribution remain host/backend responsibilities. See `docs/AR_CALIBRATION_PROFILE_REGISTRY_V1.md`.


### S25 trusted calibration distribution service

The `Backend/camera` Quarkus module now contains a durable PostgreSQL/Flyway registry API for exact-identity profile publication, resolution, revocation and audit history. Publishing requires independently configured Ed25519 publisher and reviewer trust roots, digest-bound signatures and S23 validation-session provenance. Service-only scopes protect registry operations; an active-identity uniqueness index and append-only audit trigger harden persistence. The raw signed payload is retained byte-for-byte as TEXT. This is not a marketplace/CDN or key-management service; configure trust roots and verify S21/S22 semantics in the trusted publishing pipeline. See `docs/AR_CALIBRATION_TRUSTED_DISTRIBUTION_V1.md`.


### S26 calibration revocation ledger

The `ar_engine` package exports ordered registry event/page contracts, an injected signature-verifier boundary and an immutable revocation ledger. It validates event ordering and digest-bound tombstones, and fails closed when synchronization is missing/stale or the device clock rolls back. Secure persistence, a concrete Ed25519 verifier and resolver/cache wiring remain host responsibilities. See `docs/AR_CALIBRATION_REVOCATION_SYNC_V1.md`.


### S26b calibration trust-key lifecycle

The `ar_engine` package exports signed trust-manifest contracts, an immutable trust-root store, publisher/reviewer key-purpose isolation, active/retiring/revoked policy and a trust-aware event verifier. Compromised keys are rejected immediately; planned retirement permits only pre-cutoff signatures. Offline root rotation remains out-of-band. Concrete cryptography, backend manifest distribution and rollback-resistant storage are host responsibilities. See `docs/AR_CALIBRATION_TRUST_KEY_LIFECYCLE_V1.md`.


### S26c calibration trust runtime persistence

The engine exports `ARCalibrationTrustRuntime` and `ARCalibrationTrustRuntimeSnapshot` to coordinate S26b trust roots and the S26 revocation ledger. Host persistence uses an atomic revision compare-and-swap over the complete manifest/key set, event cursor and tombstones; memory is updated only after commit. Restore is required before trust updates and profile use. This is a host adapter contract, not secure storage, concrete cryptography, backend manifest distribution or automatic S24 cache interception. See [S26c runtime persistence](../../docs/AR_CALIBRATION_TRUST_RUNTIME_V1.md).


### S26i atomic calibration root runtime

The ar_engine trust runtime snapshot now includes active/recovery offline root anchors and root-transition generation alongside the complete manifest and revocation ledger. Root rotation and emergency recovery become active only after a full-snapshot CAS commit; post-transition profile trust fails closed until a higher-generation manifest signed by the replacement root is applied. Host secure storage, anti-rollback and cross-process CAS remain integration requirements. See [S26i atomic root runtime](../../docs/AR_CALIBRATION_ROOT_ATOMIC_RUNTIME_V1.md).


### S26j calibration runtime access enforcement

`ar_engine` adds a precision-sensitive access gateway and revision-bound calibration leases, exact S25 reviewer-attestation binding, and a cache facade that re-resolves on every read. Direct low-level registry resolution is deprecated for migration but remains callable; application hosts must audit and remove bypass paths. See [S26j access enforcement](../../docs/AR_CALIBRATION_RUNTIME_ACCESS_ENFORCEMENT_V1.md).


### S26k Java/Dart calibration signature interoperability

The ar_engine and Backend/camera test suites share an S25 golden fixture for exact publisher-digest and reviewer-attestation Ed25519 verification, including SPKI decoding and timestamp precision boundaries. Backend publication rejects nanosecond values that Dart cannot preserve. This is test interoperability, not production key provisioning or app-wide consumer migration. See docs/AR_CALIBRATION_S25_INTEROPERABILITY_V1.md.


### S26l application calibration consumer boundary

The Jezaku app audit distinguishes manual anchor placement corrections and session-local AR poses from device-specific camera calibration profiles. It adds an architecture regression test against direct low-level registry resolution and documents the missing host bootstrap prerequisites: authenticated profile/proof client, pinned root, atomic anti-rollback trust persistence and lease-based application. See `docs/AR_CALIBRATION_APP_CONSUMER_AUDIT_V1.md`.
