import 'package:ar_engine/ar_engine.dart' show ARRecordingState;
import 'package:jejaku/features/ar_viewer/hud/ar_hud_state.dart';
import 'package:jejaku/features/ar_viewer/services/ar_pose_status.dart';

/// Which layers of the AR viewer's overlay are on screen right now.
///
/// Combines what the viewer switched on in the HUD with what the session is
/// doing, so the rules live in one tested place instead of among the widget
/// building. Two rules are deliberate:
///
/// - the bottom panel stays up while a recording is running, so it can always
///   be stopped even with the rest of the UI hidden;
/// - the anchor cards follow only the "Anchor overlays" switch, not the master
///   HUD toggle, so hiding the HUD for a clean shot keeps frames in view.
class ARHudLayers {
  const ARHudLayers({
    required this.anchors,
    required this.aimGuide,
    required this.edgeScrim,
    required this.statusChips,
    required this.interruptionPanel,
    required this.trackingRecoveryHint,
    required this.quickTools,
    required this.radar,
    required this.bottomPanel,
    required this.infoDashboard,
    required this.recordingPanel,
  });

  factory ARHudLayers.of({
    required ARHudState hud,
    required bool hasARController,
    required bool isResumingARSession,
    required String? resumeError,
    required ARPoseStatus poseStatus,
    required ARRecordingState recordingState,
  }) {
    return ARHudLayers(
      anchors: hud.isEnabled(ARHudPanel.anchors),
      aimGuide: hud.isShown(ARHudPanel.aimGuide),
      edgeScrim: hud.masterVisible,
      statusChips: hud.isShown(ARHudPanel.statusChips),
      interruptionPanel:
          (isResumingARSession && hasARController) || resumeError != null,
      trackingRecoveryHint:
          hud.masterVisible && hasARController && !poseStatus.hasFreshPose,
      quickTools: hud.isShown(ARHudPanel.quickTools),
      radar: hud.isShown(ARHudPanel.radar),
      bottomPanel: hud.isShown(ARHudPanel.bottomPanel) ||
          recordingState != ARRecordingState.idle,
      infoDashboard: hud.isShown(ARHudPanel.infoDashboard),
      recordingPanel: hud.isEnabled(ARHudPanel.recording),
    );
  }

  /// Photo cards over the camera.
  final bool anchors;

  /// Outline of where a captured frame will hang.
  final bool aimGuide;

  /// Edge scrims that keep controls readable over bright skies.
  final bool edgeScrim;

  final bool statusChips;

  /// "Resuming AR" / "AR needs to restart" banner.
  final bool interruptionPanel;

  /// Guidance for regaining tracking.
  final bool trackingRecoveryHint;

  final bool quickTools;
  final bool radar;

  /// The dock with the pills, panels and action buttons.
  final bool bottomPanel;

  /// Pills, focused-frame and journey panels inside the bottom panel.
  final bool infoDashboard;

  /// Capture strip inside the bottom panel, when the viewer enabled it.
  final bool recordingPanel;
}
