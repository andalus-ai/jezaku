import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';

/// Pure decisions behind staging an AR photo: what to tell the person, what
/// to record about the wall it hangs on, and which way the review preview
/// should look.
abstract final class ARSnapshotStaging {
  static const nativeStagedMessage = 'AR snapshot staged for publishing';
  static const visualStagedMessage =
      'AR visual snapshot staged for publishing';
  static const unavailableMessage = 'AR snapshot unavailable';

  /// Which confirmation (or reason) to show after capturing.
  ///
  /// The native capture wins. When it failed, the screen is photographed
  /// instead; that fallback is announced only when it produced an image, and
  /// otherwise the native error is what the person sees.
  static String message({
    required bool nativeSucceeded,
    String? nativeErrorMessage,
    required bool visualFallbackStaged,
  }) {
    if (nativeSucceeded) {
      return nativeStagedMessage;
    }
    if (visualFallbackStaged) {
      return visualStagedMessage;
    }
    return nativeErrorMessage ?? unavailableMessage;
  }

  static String failureMessage(Object error) => 'AR snapshot failed: $error';

  /// [base] diagnostics plus, when the person pinned the photo to a surface,
  /// where and on what.
  static Map<String, Object?> diagnostics(
    Map<String, Object?> base,
    AnchorLocalPose? localPose,
  ) {
    return <String, Object?>{
      ...base,
      if (localPose != null) ...{
        'localSurfacePose': localPose.toMap(),
        'localSurfacePoseLabel': localPose.surfaceLabel,
      },
    };
  }

  /// Direction the camera looks, for the review preview. Straight ahead
  /// (negative Z) until AR reports a camera pose.
  static ARVector3 cameraForward(ARPose? cameraPose) {
    if (cameraPose == null) {
      return ARVector3.forward;
    }
    return cameraPose.rotation.rotateVector(ARVector3.forward).normalized;
  }
}
