import 'package:ar_engine/ar_engine.dart' show ARRecordingState;
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/hud/ar_hud_layers.dart';
import 'package:jejaku/features/ar_viewer/hud/ar_hud_state.dart';
import 'package:jejaku/features/ar_viewer/services/ar_pose_status.dart';

final _now = DateTime.utc(2026, 12, 8, 9);

final _freshPose = ARPoseStatus(isTracking: true, lastFrameAt: _now, now: _now);
final _lostPose = ARPoseStatus(isTracking: false, lastFrameAt: _now, now: _now);
final _noPose = ARPoseStatus(isTracking: null, lastFrameAt: null, now: _now);

final _everything = ARHudState(enabled: ARHudPanel.values.toSet());

final _nothing = ARHudState(enabled: <ARHudPanel>{});

ARHudLayers _layers({
  ARHudState? hud,
  bool hasController = true,
  bool resuming = false,
  String? resumeError,
  ARPoseStatus? pose,
  ARRecordingState recording = ARRecordingState.idle,
}) {
  return ARHudLayers.of(
    hud: hud ?? _everything,
    hasARController: hasController,
    isResumingARSession: resuming,
    resumeError: resumeError,
    poseStatus: pose ?? _freshPose,
    recordingState: recording,
  );
}

void main() {
  group('with every panel on', () {
    test('all panel layers are shown while tracking is healthy', () {
      final layers = _layers();

      expect(layers.anchors, isTrue);
      expect(layers.aimGuide, isTrue);
      expect(layers.edgeScrim, isTrue);
      expect(layers.statusChips, isTrue);
      expect(layers.quickTools, isTrue);
      expect(layers.radar, isTrue);
      expect(layers.bottomPanel, isTrue);
      expect(layers.infoDashboard, isTrue);
      expect(layers.recordingPanel, isTrue);
    });

    test('banners stay hidden when nothing is wrong', () {
      final layers = _layers();

      expect(layers.interruptionPanel, isFalse);
      expect(layers.trackingRecoveryHint, isFalse);
    });
  });

  group('with every panel off', () {
    test('only the edge scrim remains', () {
      final layers = _layers(hud: _nothing);

      expect(layers.anchors, isFalse);
      expect(layers.aimGuide, isFalse);
      expect(layers.statusChips, isFalse);
      expect(layers.quickTools, isFalse);
      expect(layers.radar, isFalse);
      expect(layers.bottomPanel, isFalse);
      expect(layers.infoDashboard, isFalse);
      expect(layers.recordingPanel, isFalse);
      expect(layers.edgeScrim, isTrue);
    });
  });

  group('hiding the whole HUD', () {
    final hidden = _everything.toggledMaster();

    test('hides the panels and the scrim', () {
      final layers = _layers(hud: hidden);

      expect(layers.aimGuide, isFalse);
      expect(layers.edgeScrim, isFalse);
      expect(layers.statusChips, isFalse);
      expect(layers.quickTools, isFalse);
      expect(layers.radar, isFalse);
      expect(layers.bottomPanel, isFalse);
      expect(layers.infoDashboard, isFalse);
    });

    test('keeps the anchor cards, which follow only their own switch', () {
      expect(_layers(hud: hidden).anchors, isTrue);
      expect(
        _layers(hud: hidden.withPanel(ARHudPanel.anchors, enabled: false))
            .anchors,
        isFalse,
      );
    });

    test('keeps the capture strip choice for when the HUD returns', () {
      expect(_layers(hud: hidden).recordingPanel, isTrue);
    });

    test('suppresses the tracking hint but not a session interruption', () {
      final layers = _layers(
        hud: hidden,
        pose: _lostPose,
        resumeError: 'Camera is in use',
      );

      expect(layers.trackingRecoveryHint, isFalse);
      expect(layers.interruptionPanel, isTrue);
    });
  });

  group('recording', () {
    test('keeps the bottom panel up so it can be stopped', () {
      final hiddenHud = _nothing.withPanel(
        ARHudPanel.bottomPanel,
        enabled: false,
      );

      for (final state in [
        ARRecordingState.recording,
        ARRecordingState.paused,
        ARRecordingState.processing,
      ]) {
        expect(_layers(hud: hiddenHud, recording: state).bottomPanel, isTrue);
      }
    });

    test('keeps it up even when the whole HUD is hidden', () {
      final layers = _layers(
        hud: _everything.toggledMaster(),
        recording: ARRecordingState.recording,
      );

      expect(layers.bottomPanel, isTrue);
      expect(layers.infoDashboard, isFalse);
    });

    test('an idle recorder adds nothing', () {
      expect(_layers(hud: _nothing).bottomPanel, isFalse);
    });
  });

  group('tracking recovery hint', () {
    test('shows when AR lost tracking', () {
      expect(_layers(pose: _lostPose).trackingRecoveryHint, isTrue);
    });

    test('shows before the first AR frame arrives', () {
      expect(_layers(pose: _noPose).trackingRecoveryHint, isTrue);
    });

    test('needs an AR controller to recover', () {
      expect(
        _layers(pose: _lostPose, hasController: false).trackingRecoveryHint,
        isFalse,
      );
    });
  });

  group('interruption panel', () {
    test('shows while resuming with a controller', () {
      expect(_layers(resuming: true).interruptionPanel, isTrue);
    });

    test('does not show a resume without a controller', () {
      expect(
        _layers(resuming: true, hasController: false).interruptionPanel,
        isFalse,
      );
    });

    test('shows a resume error even without a controller', () {
      expect(
        _layers(resumeError: 'boom', hasController: false).interruptionPanel,
        isTrue,
      );
    });
  });
}
