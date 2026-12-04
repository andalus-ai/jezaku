import 'dart:typed_data';

import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/camera/models/capture_anchor_preset.dart';
import 'package:jejaku/features/camera/models/capture_recording_draft.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';

const _unchanged = Object();

/// What the capture flow holds right now: the live preview readings, and the
/// staged capture (photo, import, AR snapshot or AR recording) once one exists.
class CaptureSessionState {
  const CaptureSessionState({
    required this.previewSnapshot,
    this.capturedSnapshot,
    this.capturedBytes,
    this.recordingDraft,
    this.capturedAt,
    this.draftSource = CaptureDraftSource.camera,
    this.anchorPreset = CaptureAnchorPreset.standard,
    this.localPose,
    this.arDiagnostics,
  });

  final CaptureSensorSnapshot previewSnapshot;
  final CaptureSensorSnapshot? capturedSnapshot;
  final Uint8List? capturedBytes;
  final CaptureRecordingDraft? recordingDraft;
  final DateTime? capturedAt;
  final CaptureDraftSource draftSource;
  final CaptureAnchorPreset anchorPreset;
  final AnchorLocalPose? localPose;
  final Map<String, Object?>? arDiagnostics;

  CaptureSensorSnapshot get activeSnapshot {
    return capturedSnapshot ?? previewSnapshot;
  }

  bool get hasCapturedSnapshot => capturedSnapshot != null;

  bool get hasCapturedBytes => capturedBytes != null;

  bool get hasRecordingDraft => recordingDraft != null;

  bool get hasArDiagnostics =>
      arDiagnostics != null && arDiagnostics!.isNotEmpty;

  ARCaptureDiagnostics? get arCaptureDiagnostics {
    return ARCaptureDiagnostics.tryFromMap(arDiagnostics);
  }

  List<String> get arDiagnosticsMetadataLabels {
    return arCaptureDiagnostics?.metadataLabels ?? const <String>[];
  }

  double get anchorRadiusMeters => anchorPreset.radiusMeters;

  String get anchorPlanLabel {
    return anchorPreset.planLabel;
  }

  String get anchorTypeLabel {
    if (draftSource != CaptureDraftSource.camera && hasCapturedSnapshot) {
      return '${activeSnapshot.anchorType} - ${anchorPreset.label} plan';
    }
    return anchorPreset.anchorType;
  }

  String get statusLabel {
    if (!hasCapturedSnapshot) {
      return 'Live preview';
    }
    return switch (draftSource) {
      CaptureDraftSource.camera => 'Captured snapshot',
      CaptureDraftSource.importedPhoto => 'Imported photo',
      CaptureDraftSource.arSnapshot => 'AR snapshot',
      CaptureDraftSource.arRecording => 'AR screen recording',
    };
  }

  String get captureTimeLabel {
    final timestamp = capturedAt;
    if (timestamp == null) {
      return 'Not captured yet';
    }
    return _formatClock(timestamp);
  }

  CaptureSessionState copyWith({
    CaptureSensorSnapshot? previewSnapshot,
    Object? capturedSnapshot = _unchanged,
    Object? capturedBytes = _unchanged,
    Object? recordingDraft = _unchanged,
    Object? capturedAt = _unchanged,
    CaptureDraftSource? draftSource,
    CaptureAnchorPreset? anchorPreset,
    Object? localPose = _unchanged,
    Object? arDiagnostics = _unchanged,
  }) {
    return CaptureSessionState(
      previewSnapshot: previewSnapshot ?? this.previewSnapshot,
      capturedSnapshot: identical(capturedSnapshot, _unchanged)
          ? this.capturedSnapshot
          : capturedSnapshot as CaptureSensorSnapshot?,
      capturedBytes: identical(capturedBytes, _unchanged)
          ? this.capturedBytes
          : capturedBytes as Uint8List?,
      recordingDraft: identical(recordingDraft, _unchanged)
          ? this.recordingDraft
          : recordingDraft as CaptureRecordingDraft?,
      capturedAt: identical(capturedAt, _unchanged)
          ? this.capturedAt
          : capturedAt as DateTime?,
      draftSource: draftSource ?? this.draftSource,
      anchorPreset: anchorPreset ?? this.anchorPreset,
      localPose: identical(localPose, _unchanged)
          ? this.localPose
          : localPose as AnchorLocalPose?,
      arDiagnostics: identical(arDiagnostics, _unchanged)
          ? this.arDiagnostics
          : _normalizeARDiagnosticsPayload(arDiagnostics),
    );
  }
}

/// Where the staged capture came from.
enum CaptureDraftSource {
  camera,
  importedPhoto,
  arSnapshot,
  arRecording,
}

String _formatClock(DateTime timestamp) {
  final local = timestamp.toLocal();
  return '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

Map<String, Object?>? _normalizeARDiagnosticsPayload(Object? source) {
  return ARCaptureDiagnostics.tryNormalizeSyncableMap(source);
}
