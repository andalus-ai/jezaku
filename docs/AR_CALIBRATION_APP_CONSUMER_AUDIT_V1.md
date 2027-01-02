# S26l — Jezaku Application Calibration Consumer Audit

## Scope

This slice audits the current Flutter application boundary for S25/S24 camera calibration profiles. It distinguishes three different concepts that must not be conflated:

1. **Camera calibration profiles** — device/camera/lens-specific intrinsics, distortion and sensor-to-camera extrinsics resolved by the S24 registry and authenticated through the S25/S26 trust runtime.
2. **Anchor placement corrections** — user-authored east/north/up offsets on a saved Jezaku memory.
3. **AR session poses** — session-local poses captured from live hit tests and camera tracking.

Only the first category is governed by `ARCalibrationRuntimeAccess`. Manual anchor corrections and ordinary session-local poses are not camera calibration profiles.

## Findings

| Application area | Current behavior | S26l disposition |
| --- | --- | --- |
| `UI/jezaku/lib/features/home/screens/memory_calibration_screen.dart` | Edits manual east/north/up corrections on one saved anchor and can navigate back to the AR viewer. | Not a camera calibration profile consumer. Keep its existing manual correction workflow separate. |
| `UI/jezaku/lib/features/calibration/` | Presents placement-quality issues and applies/undoes suggested anchor corrections. | Not a camera calibration profile registry or cache. |
| `UI/jezaku/lib/features/camera/` | Captures images and sensor metadata, including GPS/heading/tilt diagnostics. | No S24 profile selection or camera-intrinsics application path identified in the reviewed capture flow. |
| `UI/jezaku/lib/features/ar_viewer/` | Uses AR hit tests, camera poses, local anchor poses and geospatial placement. | Session pose and placement flows; no S24/S25 camera calibration profile consumer identified in the reviewed viewer entry points and pose services. |
| Application startup | Provides model/media/diagnostics/auth stores and AR providers. | No calibration trust runtime, trust-manifest bootstrap, durable trust snapshot adapter or profile registry provider is currently composed at app startup. |

The app depends on `ar_engine`, but dependency presence is not evidence that the S24/S25 camera calibration profile APIs are being used. The current manual anchor correction UI is not a substitute for camera intrinsic/extrinsic calibration.

## S26l implementation

- Adds `test/architecture/calibration_registry_bypass_test.dart`, which scans application Dart source under `lib/` and rejects direct registry-style `.resolve(...)` calls and fully qualified `ARCalibrationProfileRegistry.resolve(...)` calls.
- Keeps the low-level registry API available inside `ar_engine` for compatibility and package-level tests; the application architecture test prevents a direct app call from being introduced unnoticed.
- Does not invent a fake runtime, empty trust store or placeholder calibration profile just to wire an unused feature into app startup.
- Does not migrate manual anchor offsets or session-local poses into the camera calibration trust system.

The architecture test is a regression guard, not a proof against reflection, indirect aliases, generated code or external packages. Any future host composition must be reviewed to ensure the registry is used only behind `ARTrustedCalibrationProfileResolver` and `ARCalibrationRuntimeAccess`; consumers must retain a short-lived lease and call `revalidate` with a fresh request immediately before applying its profile.

## Required before enabling production camera calibration

1. Add an authenticated backend client for exact-identity profile resolution and proof retrieval.
2. Provision and pin the offline root independently of downloaded manifests.
3. Implement authenticated, atomic and anti-rollback persistence for the complete trust runtime snapshot (root anchors, manifest/key set, revocation ledger and revision).
4. Restore and verify the trust runtime before any precision-sensitive profile use.
5. Compose the concrete Ed25519 verifiers, S24 registry, S25 proof source and S26 runtime behind one application-owned provider/service.
6. Require exact platform/device/camera/lens/sensor-frame/camera-frame/image-geometry identity; never fall back to a nearby model.
7. Route every camera intrinsic/extrinsic application through a fresh trusted lease and revalidate immediately before use.
8. Audit caches, native adapters, background jobs and copied calibration values. Do not persist a resolved profile outside the trusted lease boundary.
9. Add app integration tests for unknown keys, invalid signatures, revoked digest, stale feed, expired profile, clock rollback, root transition, persistence failure and device identity mismatch.

S26l does not claim these production prerequisites are implemented. No profile resolution/application path currently exists in the reviewed Jezaku app areas, so the safe action is to preserve the boundary and make future bypasses visible rather than fabricate an integration without a backend client and secure host storage.

## Validation

The app architecture regression test is authored. Flutter tests, analyzer and formatter were not run locally. CI must execute the new test before merge. No production camera calibration profile, device accuracy or secure-storage guarantee is claimed.
