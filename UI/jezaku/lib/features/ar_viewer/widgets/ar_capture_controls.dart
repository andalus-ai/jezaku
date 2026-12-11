import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_capture_readiness_trend.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_capture_status_presentation.dart';
import 'package:jejaku/features/ar_viewer/states/ar_capture_provider.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// Status line and snapshot / record / pause / cancel buttons of the AR
/// viewer's capture strip. Owns no capture logic: it draws [state] and
/// forwards presses.
class ARCaptureControls extends StatelessWidget {
  const ARCaptureControls({
    super.key,
    required this.state,
    required this.readinessTrend,
    required this.onSnapshot,
    required this.onRecord,
    required this.onPause,
    required this.onResume,
    required this.onCancel,
  });

  final ARViewerCaptureState state;
  final ARCaptureReadinessTrend? readinessTrend;
  final VoidCallback onSnapshot;
  final VoidCallback onRecord;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final isActiveRecording =
        state.recordingState == ARRecordingState.recording;
    final isPaused = state.recordingState == ARRecordingState.paused;
    final canToggleRecord = state.canStartRecording || state.canStopRecording;
    final pauseAction = state.canPauseRecording
        ? onPause
        : state.canResumeRecording
            ? onResume
            : null;

    return DecoratedBox(
      key: const ValueKey('ar_capture_controls'),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(color: Colors.white24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: JzSpacing.sm),
        child: Row(
          children: [
            Tooltip(
              message: state.errorMessage ?? state.statusLabel,
              child: Icon(
                captureStatusIcon(state),
                color: captureStatusColor(state),
                size: 20,
              ),
            ),
            const SizedBox(width: JzSpacing.sm),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.statusLabel,
                    key: const ValueKey('ar_capture_status_label'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (state.readinessActionLabel != null)
                    Text(
                      state.readinessActionLabel!,
                      key: const ValueKey('ar_capture_readiness_action_label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: state.activeReadiness?.isBlocked == true
                            ? Colors.redAccent.shade100
                            : Colors.amberAccent.shade100,
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  if (state.readinessDetailLabel != null)
                    Text(
                      state.readinessDetailLabel!,
                      key: const ValueKey('ar_capture_readiness_detail_label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: state.activeReadiness?.isBlocked == true
                            ? Colors.redAccent.shade100
                            : Colors.amberAccent.shade100,
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (readinessTrend != null)
                    Text(
                      readinessTrend!.label,
                      key: const ValueKey('ar_capture_readiness_trend_label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: readinessTrend!.color,
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  if (state.hasRecordingProgress)
                    Text(
                      state.recordingProgressLabel,
                      key: const ValueKey(
                        'ar_capture_recording_progress_label',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (state.recordingLiveQualityWarningLabel != null)
                    Text(
                      '${state.recordingLiveQualityWarningLabel} - '
                      '${state.recordingLiveQualityDetailLabel}',
                      key: const ValueKey(
                        'ar_capture_recording_quality_warning_label',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.amberAccent.shade100,
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: JzSpacing.sm),
            ARCaptureIconButton(
              key: const ValueKey('ar_capture_snapshot_button'),
              tooltip: state.canCaptureSnapshot
                  ? 'Capture AR snapshot'
                  : state.snapshotUnavailableLabel,
              icon: Icons.camera_alt_outlined,
              color: Colors.cyanAccent.shade100,
              onPressed:
                  state.canCaptureSnapshot && !state.isBusy ? onSnapshot : null,
            ),
            const SizedBox(width: JzSpacing.xs),
            ARCaptureIconButton(
              key: const ValueKey('ar_capture_record_button'),
              tooltip: state.canStopRecording
                  ? 'Stop AR screen recording'
                  : state.canStartRecording
                      ? 'Start AR screen recording'
                      : state.recordingUnavailableLabel,
              icon: state.canStopRecording
                  ? Icons.stop_circle_outlined
                  : Icons.fiber_manual_record,
              color: isActiveRecording || isPaused
                  ? Colors.redAccent.shade100
                  : Colors.greenAccent.shade100,
              emphasized: isActiveRecording,
              onPressed: canToggleRecord ? onRecord : null,
            ),
            const SizedBox(width: JzSpacing.xs),
            ARCaptureIconButton(
              key: const ValueKey('ar_capture_pause_button'),
              tooltip: isPaused
                  ? 'Resume AR screen recording'
                  : 'Pause AR screen recording',
              icon: isPaused ? Icons.play_arrow : Icons.pause,
              color: Colors.amberAccent.shade100,
              onPressed: pauseAction,
            ),
            const SizedBox(width: JzSpacing.xs),
            ARCaptureIconButton(
              key: const ValueKey('ar_capture_cancel_button'),
              tooltip: 'Discard AR screen recording',
              icon: Icons.close,
              color: Colors.white70,
              onPressed: state.canCancelRecording ? onCancel : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact translucent icon button used by [ARCaptureControls].
class ARCaptureIconButton extends StatelessWidget {
  const ARCaptureIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onPressed,
    this.emphasized = false,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      padding: EdgeInsets.zero,
      iconSize: 20,
      color: color,
      disabledColor: Colors.white.withValues(alpha: 0.26),
      style: IconButton.styleFrom(
        backgroundColor: emphasized
            ? Colors.red.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.08),
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.05),
      ),
      icon: Icon(icon),
    );
  }
}

