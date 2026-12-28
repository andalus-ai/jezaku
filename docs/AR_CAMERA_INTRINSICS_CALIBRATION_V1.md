# Camera intrinsics and lens-distortion contract (S22)

S22 adds a provider-neutral contract for mapping points expressed in the exact calibrated camera coordinate frame into pixels for one exact camera, physical lens/module, device model, and image-processing geometry.

## Contract

- `ARCameraIntrinsics` stores focal lengths and principal point in pixels, bound to exact processed-image dimensions.
- `ARCameraLensDistortion` supports no distortion or Brown–Conrady radial (`k1,k2,k3`) and tangential (`p1,p2`) coefficients.
- `ARCameraImageGeometry` records sensor dimensions, crop rectangle, output dimensions, and a caller-defined pipeline identity. Crop bounds and output dimensions are validated; scale factors are explicit.
- `ARVerifiedCameraIntrinsics` binds the above to exact platform, device model, camera ID, camera coordinate-frame ID, lens ID, calibration method, evidence reference, calibration tool version, and validity interval.
- Reprojection RMS and maximum error are recorded in pixels and gated against caller-supplied acceptance thresholds.
- Resolution fails closed for camera/lens/model mismatch, any crop/scale/pipeline mismatch, future/stale/expired calibration, or excessive reprojection error.

## Projection semantics

Camera convention is +X right, +Y down, +Z forward. Projection accepts camera-frame points in metres and returns pixel coordinates in the declared processed image. Points at or behind the camera plane and non-finite values are rejected. Brown–Conrady distortion is applied before focal-length/principal-point mapping. Coordinates are not clipped to image bounds.

## Boundaries

This is a data/validation/projection contract, not a calibration solver. It does not acquire images, detect calibration targets, estimate coefficients, validate evidence references, model rolling shutter, chromatic aberration, focus/zoom changes, stabilization warps, or time synchronization. The pipeline identity is an opaque caller-supplied identifier; callers must version it whenever crop, rotation, resize, binning, stabilization or resampling behavior changes.

S22 intrinsics are independent of S21 sensor-to-camera extrinsics. Combining them requires an explicitly compatible camera frame and separate validation. No production device profile or physical accuracy claim is included.

## Validation scenarios

| ID | Scenario | Expected result |
| --- | --- | --- |
| SEN-74 | Image geometry binding | Exact sensor size, crop, output size and pipeline identity resolve; any mismatch fails closed. |
| SEN-75 | Projection fixture | Center and off-axis points match independently computed pinhole/Brown–Conrady pixel fixtures. |
| SEN-76 | Calibration quality/lifecycle | Future, stale, expired and over-threshold reprojection evidence does not resolve. |
| SEN-77 | Camera/lens isolation | Another device, camera ID or physical lens/module never reuses this profile. |
| SEN-78 | Image pipeline changes | Crop, scale, rotation/resampling pipeline changes require a separately calibrated profile. |

Deterministic unit tests validate the contract and projection arithmetic only. SEN-74..78 require independently measured target-board fixtures, real image pipelines and per-device physical validation before production profiles are approved.
