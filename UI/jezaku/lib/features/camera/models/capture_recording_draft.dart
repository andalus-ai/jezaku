import 'dart:typed_data';

import 'package:ar_engine/ar_engine.dart';

/// An AR screen recording staged for publishing, with the labels the capture
/// and publish screens show for it.
class CaptureRecordingDraft {
  const CaptureRecordingDraft({
    required this.filePath,
    required this.duration,
    required this.frameCount,
    this.targetFps,
    this.videoBitrateKbps,
    this.outputFormat,
    this.includesUIOverlay = true,
    this.includesAudio = false,
    this.fileSizeBytes,
    this.arDiagnostics,
    this.posterBytes,
  });

  final String filePath;
  final Duration duration;
  final int frameCount;
  final int? targetFps;
  final int? videoBitrateKbps;
  final String? outputFormat;
  final bool includesUIOverlay;
  final bool includesAudio;
  final int? fileSizeBytes;
  final Map<String, Object?>? arDiagnostics;

  /// A still from the recording (an image file's bytes): the cover for the
  /// published video. Null when the recorder could not give one.
  final Uint8List? posterBytes;

  bool get hasArDiagnostics =>
      arDiagnostics != null && arDiagnostics!.isNotEmpty;

  ARCaptureDiagnostics? get arCaptureDiagnostics {
    return ARCaptureDiagnostics.tryFromMap(arDiagnostics);
  }

  String get label => 'AR screen recording';

  String get detailLabel => '$durationLabel - $frameCountLabel';

  double? get actualFpsValue {
    final seconds = duration.inMilliseconds / 1000;
    if (seconds <= 0 || frameCount <= 0) {
      return null;
    }
    return frameCount / seconds;
  }

  String? get recordingQualityWarningLabel {
    final actualFps = actualFpsValue;
    final target = targetFps;
    if (actualFps == null || target == null || target <= 0) {
      return null;
    }
    final ratio = actualFps / target;
    if (ratio < 0.5) {
      return 'Low captured FPS';
    }
    if (ratio < 0.8) {
      return 'Reduced captured FPS';
    }
    return null;
  }

  String? get recordingQualityDetailLabel {
    final actualFps = actualFpsValue;
    final target = targetFps;
    if (actualFps == null || target == null || target <= 0) {
      return null;
    }
    return 'Captured ${actualFps.toStringAsFixed(1)} of $target fps target';
  }

  String get recordingHealthStatusLabel {
    return recordingQualityWarningLabel == null
        ? 'Ready to publish'
        : 'Needs quality review';
  }

  String get recordingHealthDetailLabel {
    final qualityDetail = recordingQualityDetailLabel;
    if (qualityDetail != null) {
      return qualityDetail;
    }
    return 'Recording profile captured';
  }

  List<String> get metadataLabels {
    return <String>[
      if (targetFps != null) '$targetFps fps target',
      if (actualFpsLabel != null) actualFpsLabel!,
      if (videoBitrateLabel != null) videoBitrateLabel!,
      if (outputFormatLabel != null) outputFormatLabel!,
      includesUIOverlay ? 'AR visual overlay' : 'Raw AR frame',
      includesAudio ? 'Audio on' : 'Silent',
      if (fileSizeLabel != null) fileSizeLabel!,
      ...?arCaptureDiagnostics?.metadataLabels,
    ];
  }

  String get durationLabel {
    final milliseconds = duration.inMilliseconds;
    if (milliseconds < 1000) {
      return '$milliseconds ms';
    }
    return '${(milliseconds / 1000).toStringAsFixed(1)} s';
  }

  String get frameCountLabel {
    return '$frameCount frame${frameCount == 1 ? '' : 's'}';
  }

  String? get actualFpsLabel {
    final actualFps = actualFpsValue;
    if (actualFps == null) {
      return null;
    }
    return '${actualFps.toStringAsFixed(1)} fps captured';
  }

  String? get videoBitrateLabel {
    final bitrate = videoBitrateKbps;
    if (bitrate == null || bitrate <= 0) {
      return null;
    }
    return '${(bitrate / 1000).toStringAsFixed(1)} Mbps';
  }

  String? get outputFormatLabel {
    final format = outputFormat?.trim();
    if (format == null || format.isEmpty) {
      return null;
    }
    return format.toUpperCase();
  }

  String? get fileSizeLabel {
    final bytes = fileSizeBytes;
    if (bytes == null || bytes <= 0) {
      return null;
    }
    return _formatByteCount(bytes);
  }
}

String _formatByteCount(int byteCount) {
  if (byteCount < 1024) {
    return '$byteCount B';
  }
  final kib = byteCount / 1024;
  if (kib < 1024) {
    return '${kib.toStringAsFixed(1)} KB';
  }
  return '${(kib / 1024).toStringAsFixed(1)} MB';
}
