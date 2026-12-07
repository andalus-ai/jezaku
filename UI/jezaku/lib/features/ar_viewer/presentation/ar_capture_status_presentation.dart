import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/states/ar_capture_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Icon that best describes what the capture strip is doing right now.
IconData captureStatusIcon(ARViewerCaptureState state) {
  if (state.errorMessage != null) {
    return Icons.error_outline;
  }
  if (state.isAttaching) {
    return Icons.hourglass_top;
  }
  if (!state.hasController) {
    return Icons.sensors_off;
  }
  if (state.hasReadinessWarning) {
    return state.activeReadiness?.isBlocked == true
        ? Icons.block
        : Icons.warning_amber_outlined;
  }
  if (state.isCapturingSnapshot) {
    return Icons.camera;
  }
  if (state.isRecordingActionPending ||
      state.recordingState == ARRecordingState.processing) {
    return Icons.sync;
  }
  return switch (state.recordingState) {
    ARRecordingState.recording => Icons.fiber_manual_record,
    ARRecordingState.paused => Icons.pause_circle_outline,
    ARRecordingState.idle => state.latestSnapshot?.succeeded == true
        ? Icons.check_circle_outline
        : Icons.photo_camera_outlined,
    ARRecordingState.processing => Icons.sync,
  };
}

/// Tint for [captureStatusIcon]: red for trouble, amber for warnings.
Color captureStatusColor(ARViewerCaptureState state) {
  if (state.errorMessage != null) {
    return Colors.redAccent.shade100;
  }
  if (!state.hasController) {
    return Colors.white54;
  }
  if (state.hasReadinessWarning) {
    return state.activeReadiness?.isBlocked == true
        ? Colors.redAccent.shade100
        : Colors.amberAccent.shade100;
  }
  return switch (state.recordingState) {
    ARRecordingState.recording => Colors.redAccent.shade100,
    ARRecordingState.paused => Colors.amberAccent.shade100,
    ARRecordingState.processing => Colors.blueAccent.shade100,
    ARRecordingState.idle => state.latestSnapshot?.succeeded == true ||
            state.latestRecording?.succeeded == true
        ? Colors.greenAccent.shade100
        : Colors.cyanAccent.shade100,
  };
}
