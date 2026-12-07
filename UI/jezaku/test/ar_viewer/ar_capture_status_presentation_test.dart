import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_capture_status_presentation.dart';
import 'package:jejaku/features/ar_viewer/states/ar_capture_provider.dart';
import 'package:material_ui/material_ui.dart';

const _blocked = ARSessionReadiness(
  level: ARSessionReadinessLevel.blocked,
  label: 'Camera feed stale',
  detailLabel: 'Move the device slowly.',
  canPlaceAnchors: false,
  canCaptureSnapshot: false,
  canRecord: false,
  primaryIssue: ARSessionHealthIssue.staleCameraFrame,
);

const _limited = ARSessionReadiness(
  level: ARSessionReadinessLevel.limited,
  label: 'Low light',
  detailLabel: 'Move to a brighter area.',
  canPlaceAnchors: false,
  canCaptureSnapshot: true,
  canRecord: true,
  primaryIssue: ARSessionHealthIssue.lowLight,
);

void main() {
  group('captureStatusIcon', () {
    test('an error wins over everything else', () {
      const state = ARViewerCaptureState(
        hasController: true,
        isAttaching: true,
        errorMessage: 'boom',
      );
      expect(captureStatusIcon(state), Icons.error_outline);
    });

    test('attaching shows an hourglass', () {
      expect(
        captureStatusIcon(const ARViewerCaptureState(isAttaching: true)),
        Icons.hourglass_top,
      );
    });

    test('no controller shows the sensors-off icon', () {
      expect(
        captureStatusIcon(const ARViewerCaptureState()),
        Icons.sensors_off,
      );
    });

    test('readiness warnings distinguish blocked from limited', () {
      expect(
        captureStatusIcon(
          const ARViewerCaptureState(hasController: true, readiness: _blocked),
        ),
        Icons.block,
      );
      expect(
        captureStatusIcon(
          const ARViewerCaptureState(hasController: true, readiness: _limited),
        ),
        Icons.warning_amber_outlined,
      );
    });

    test('an active snapshot and pending actions show progress icons', () {
      expect(
        captureStatusIcon(
          const ARViewerCaptureState(
            hasController: true,
            isCapturingSnapshot: true,
          ),
        ),
        Icons.camera,
      );
      expect(
        captureStatusIcon(
          const ARViewerCaptureState(
            hasController: true,
            isRecordingActionPending: true,
          ),
        ),
        Icons.sync,
      );
    });

    test('recording states map to their own icons', () {
      IconData iconFor(ARRecordingState recording) => captureStatusIcon(
            ARViewerCaptureState(hasController: true, recordingState: recording),
          );
      expect(iconFor(ARRecordingState.recording), Icons.fiber_manual_record);
      expect(iconFor(ARRecordingState.paused), Icons.pause_circle_outline);
      expect(iconFor(ARRecordingState.processing), Icons.sync);
      expect(iconFor(ARRecordingState.idle), Icons.photo_camera_outlined);
    });
  });

  group('captureStatusColor', () {
    test('an error is red and a missing controller is muted', () {
      expect(
        captureStatusColor(const ARViewerCaptureState(errorMessage: 'boom')),
        Colors.redAccent.shade100,
      );
      expect(
        captureStatusColor(const ARViewerCaptureState()),
        Colors.white54,
      );
    });

    test('readiness warnings are red when blocked and amber when limited', () {
      expect(
        captureStatusColor(
          const ARViewerCaptureState(hasController: true, readiness: _blocked),
        ),
        Colors.redAccent.shade100,
      );
      expect(
        captureStatusColor(
          const ARViewerCaptureState(hasController: true, readiness: _limited),
        ),
        Colors.amberAccent.shade100,
      );
    });

    test('recording states are tinted by what they mean', () {
      Color colorFor(ARRecordingState recording) => captureStatusColor(
            ARViewerCaptureState(hasController: true, recordingState: recording),
          );
      expect(colorFor(ARRecordingState.recording), Colors.redAccent.shade100);
      expect(colorFor(ARRecordingState.paused), Colors.amberAccent.shade100);
      expect(
        colorFor(ARRecordingState.processing),
        Colors.blueAccent.shade100,
      );
      expect(colorFor(ARRecordingState.idle), Colors.cyanAccent.shade100);
    });
  });
}
