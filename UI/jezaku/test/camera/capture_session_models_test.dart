import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_anchor_preset.dart';
import 'package:jejaku/features/camera/models/capture_recording_draft.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/models/capture_session_state.dart';

const _preview = CaptureSensorSnapshot(
  latitude: -6.9175,
  longitude: 107.6191,
  altitudeMeters: 714.2,
  headingDegrees: 90,
  pitchDegrees: -2,
  rollDegrees: 0.4,
  gpsAccuracyMeters: 3.2,
  anchorType: 'Hybrid geo/orientation',
  captureSource: 'GPS + compass + gyro',
);

CaptureRecordingDraft _draft({
  Duration duration = const Duration(seconds: 1),
  int frameCount = 30,
  int? targetFps = 30,
  int? videoBitrateKbps,
  String? outputFormat,
  bool includesUIOverlay = true,
  bool includesAudio = false,
  int? fileSizeBytes,
}) {
  return CaptureRecordingDraft(
    filePath: '/tmp/clip.mp4',
    duration: duration,
    frameCount: frameCount,
    targetFps: targetFps,
    videoBitrateKbps: videoBitrateKbps,
    outputFormat: outputFormat,
    includesUIOverlay: includesUIOverlay,
    includesAudio: includesAudio,
    fileSizeBytes: fileSizeBytes,
  );
}

void main() {
  group('CaptureAnchorPreset', () {
    test('widens from tight to perimeter', () {
      expect(
        [for (final p in CaptureAnchorPreset.values) p.radiusMeters],
        [15, 30, 60, 100],
      );
    });

    test('words each preset', () {
      expect(CaptureAnchorPreset.standard.label, 'Standard');
      expect(CaptureAnchorPreset.standard.planLabel, 'Standard - 30 m');
      expect(CaptureAnchorPreset.perimeter.planLabel, 'Perimeter - 100 m');
      expect(
        CaptureAnchorPreset.standard.anchorType,
        'Hybrid geo/orientation',
      );
      expect(
        CaptureAnchorPreset.tight.description,
        'Best for a single object or table.',
      );
    });
  });

  group('CaptureRecordingDraft', () {
    test('has no quality warning at the target frame rate', () {
      final draft = _draft();

      expect(draft.recordingQualityWarningLabel, isNull);
      expect(draft.recordingHealthStatusLabel, 'Ready to publish');
      expect(draft.recordingHealthDetailLabel, 'Captured 30.0 of 30 fps target');
    });

    test('warns when the captured frame rate falls short', () {
      expect(
        _draft(frameCount: 20).recordingQualityWarningLabel,
        'Reduced captured FPS',
      );
      final low = _draft(frameCount: 3);
      expect(low.recordingQualityWarningLabel, 'Low captured FPS');
      expect(low.recordingHealthStatusLabel, 'Needs quality review');
    });

    test('cannot judge quality without a target or a duration', () {
      expect(_draft(targetFps: null).recordingQualityWarningLabel, isNull);
      expect(
        _draft(targetFps: null).recordingHealthDetailLabel,
        'Recording profile captured',
      );
      expect(
        _draft(duration: Duration.zero).actualFpsValue,
        isNull,
      );
    });

    test('words duration and frame count', () {
      expect(
        _draft(duration: const Duration(milliseconds: 500)).durationLabel,
        '500 ms',
      );
      expect(
        _draft(duration: const Duration(milliseconds: 1500)).durationLabel,
        '1.5 s',
      );
      expect(_draft(frameCount: 1).frameCountLabel, '1 frame');
      expect(_draft(frameCount: 3).frameCountLabel, '3 frames');
      expect(
        _draft(frameCount: 3).detailLabel,
        '1.0 s - 3 frames',
      );
    });

    test('lists what was recorded, in order', () {
      final draft = _draft(
        frameCount: 20,
        videoBitrateKbps: 6000,
        outputFormat: ' mp4 ',
        fileSizeBytes: 2048,
      );

      expect(draft.metadataLabels, [
        '30 fps target',
        '20.0 fps captured',
        '6.0 Mbps',
        'MP4',
        'AR visual overlay',
        'Silent',
        '2.0 KB',
      ]);
    });

    test('says raw frames and audio when so recorded', () {
      final draft = _draft(includesUIOverlay: false, includesAudio: true);

      expect(draft.metadataLabels, contains('Raw AR frame'));
      expect(draft.metadataLabels, contains('Audio on'));
    });

    test('words file sizes in B, KB and MB and hides empty ones', () {
      expect(_draft(fileSizeBytes: 512).fileSizeLabel, '512 B');
      expect(_draft(fileSizeBytes: 3 * 1024 * 1024).fileSizeLabel, '3.0 MB');
      expect(_draft(fileSizeBytes: 0).fileSizeLabel, isNull);
      expect(_draft(videoBitrateKbps: 0).videoBitrateLabel, isNull);
      expect(_draft(outputFormat: '  ').outputFormatLabel, isNull);
    });
  });

  group('CaptureSessionState', () {
    const fresh = CaptureSessionState(previewSnapshot: _preview);

    test('starts as a live preview', () {
      expect(fresh.statusLabel, 'Live preview');
      expect(fresh.captureTimeLabel, 'Not captured yet');
      expect(fresh.activeSnapshot, same(_preview));
      expect(fresh.hasCapturedSnapshot, isFalse);
      expect(fresh.hasRecordingDraft, isFalse);
      expect(fresh.hasArDiagnostics, isFalse);
      expect(fresh.anchorTypeLabel, 'Hybrid geo/orientation');
      expect(fresh.anchorRadiusMeters, 30);
      expect(fresh.anchorPlanLabel, 'Standard - 30 m');
    });

    test('names the staged capture by its source', () {
      final labels = {
        for (final source in CaptureDraftSource.values)
          source: fresh
              .copyWith(
                capturedSnapshot: _preview,
                draftSource: source,
              )
              .statusLabel,
      };

      expect(labels, {
        CaptureDraftSource.camera: 'Captured snapshot',
        CaptureDraftSource.importedPhoto: 'Imported photo',
        CaptureDraftSource.arSnapshot: 'AR snapshot',
        CaptureDraftSource.arRecording: 'AR screen recording',
      });
    });

    test('a staged import states its own anchor type with the plan', () {
      final imported = fresh.copyWith(
        capturedSnapshot: _preview.copyWith(anchorType: 'Imported'),
        draftSource: CaptureDraftSource.importedPhoto,
        anchorPreset: CaptureAnchorPreset.area,
      );

      expect(imported.anchorTypeLabel, 'Imported - Area plan');
    });

    test('a camera capture takes its anchor type from the preset', () {
      final captured = fresh.copyWith(
        capturedSnapshot: _preview,
        anchorPreset: CaptureAnchorPreset.perimeter,
      );

      expect(captured.anchorTypeLabel, 'Perimeter geo/orientation');
    });

    test('shows the capture time as hours and minutes', () {
      final captured = fresh.copyWith(capturedAt: DateTime(2026, 12, 4, 9, 5));

      expect(captured.captureTimeLabel, '09:05');
    });

    test('copyWith keeps what is not named and clears what is set to null',
        () {
      final captured = fresh.copyWith(
        capturedSnapshot: _preview,
        capturedAt: DateTime(2026, 12, 4, 9, 5),
        recordingDraft: _draft(),
      );

      final renamed = captured.copyWith(anchorPreset: CaptureAnchorPreset.tight);
      expect(renamed.capturedSnapshot, same(_preview));
      expect(renamed.recordingDraft, isNotNull);
      expect(renamed.capturedAt, isNotNull);

      final cleared = captured.copyWith(
        capturedSnapshot: null,
        recordingDraft: null,
        capturedAt: null,
      );
      expect(cleared.capturedSnapshot, isNull);
      expect(cleared.recordingDraft, isNull);
      expect(cleared.capturedAt, isNull);
      expect(cleared.hasRecordingDraft, isFalse);
    });
  });
}
