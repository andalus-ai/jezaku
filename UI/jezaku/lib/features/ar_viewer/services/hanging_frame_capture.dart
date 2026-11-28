import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_diagnostics_labels.dart';
import 'package:jejaku/features/ar_viewer/services/hanging_frame_hit_selector.dart';
import 'package:jejaku/features/ar_viewer/services/hanging_frame_pose.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';

/// Outcome of turning the camera and a centre-screen hit test into the local
/// pose a hanging photo frame is saved with.
class HangingFrameCaptureResult {
  const HangingFrameCaptureResult({required this.pose, required this.log});

  /// The pose to persist, or null when none could be derived.
  final AnchorLocalPose? pose;

  /// A one-line diagnostic for the AR debug log, whether or not a pose was
  /// produced.
  final String log;
}

/// Decides where a photo frame hangs when the user captures one.
///
/// A vertical surface under the screen centre wins: the frame goes on that
/// wall at the hit distance. Otherwise it floats [fallbackDistanceMeters] along
/// the full camera ray, pitch included, so it can sit above or below eye level.
/// Either way it faces the camera's heading and stays upright
/// ([HangingFramePose.cameraYawRotation]).
///
/// Pure: the hit test itself (async, native) is done by the caller.
abstract final class HangingFrameCapture {
  static const double fallbackDistanceMeters = 1.5;

  /// Confidence recorded for a free-space pose, which no surface backs.
  static const double fallbackConfidence = 0.72;

  static const String surfaceType = 'hangingPhotoFrame';

  /// Below this squared length the camera's forward vector is treated as
  /// degenerate and no pose is produced.
  static const double minForwardLengthSquared = 0.000001;

  static HangingFrameCaptureResult fromHits({
    required ARCamera camera,
    required List<ARHitTestResult> hits,
    required DateTime capturedAt,
  }) {
    final hit = HangingFrameHitSelector.best(hits);
    final cameraPosition = camera.pose.position;
    final cameraForward = camera.pose.rotation.rotateVector(ARVector3.forward);
    if (cameraForward.lengthSquared < minForwardLengthSquared) {
      return HangingFrameCaptureResult(
        pose: null,
        log: 'capture_pose skipped: '
            'camera forward vector too small '
            'forward=${ARDiagnosticsLabels.vector(cameraForward)}',
      );
    }

    final forward = cameraForward.normalized;
    final useSurface =
        hit != null && HangingFrameHitSelector.isVerticalSurface(hit);
    final position = useSurface
        ? hit.worldPose.position
        : cameraPosition + forward * fallbackDistanceMeters;
    final rotation = HangingFramePose.cameraYawRotation(camera);
    final distance = useSurface
        ? hit.distance
        : ARVector3.distance(cameraPosition, position);

    final planeId = useSurface ? hit.planeId : null;
    final pose = AnchorLocalPose(
      x: position.x,
      y: position.y,
      z: position.z,
      qx: rotation.x,
      qy: rotation.y,
      qz: rotation.z,
      qw: rotation.w,
      planeId: planeId?.trim().isEmpty == true ? null : planeId,
      surfaceType: surfaceType,
      distanceMeters: distance,
      confidence: useSurface ? hit.confidence : fallbackConfidence,
      capturedAt: capturedAt,
    );
    return HangingFrameCaptureResult(
      pose: pose,
      log: 'capture_pose saved '
          'hits=${hits.length} '
          'selected=${HangingFrameHitSelector.describe(hit)} '
          'usedVerticalSurface=$useSurface '
          'camera=${ARDiagnosticsLabels.vector(cameraPosition)} '
          'forward=${ARDiagnosticsLabels.vector(forward)} '
          'position=${ARDiagnosticsLabels.vector(position)} '
          'rotation=${ARDiagnosticsLabels.quaternion(rotation)} '
          'distance=${distance.toStringAsFixed(3)}',
    );
  }
}
