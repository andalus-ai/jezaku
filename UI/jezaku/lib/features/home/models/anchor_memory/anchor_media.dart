part of '../anchor_memory.dart';

enum AnchorMediaType {
  cameraPhoto,
  importedPhoto,
  arSnapshot,
  arRecording,
  arModel;

  String get label {
    return switch (this) {
      AnchorMediaType.cameraPhoto => 'Camera photo',
      AnchorMediaType.importedPhoto => 'Imported photo',
      AnchorMediaType.arSnapshot => 'AR snapshot',
      AnchorMediaType.arRecording => 'AR screen recording',
      AnchorMediaType.arModel => '3D AR object',
    };
  }
}

class AnchorMediaAttachment {
  const AnchorMediaAttachment({
    required this.type,
    this.mediaId,
    this.storagePath,
    this.storedAt,
    this.bytes,
    this.filePath,
    this.duration,
    this.frameCount,
    this.targetFps,
    this.videoBitrateKbps,
    this.outputFormat,
    this.includesUIOverlay = true,
    this.includesAudio = false,
    this.fileSizeBytes,
    this.recordingQualityReviewedAt,
    this.arDiagnostics,
    this.modelAsset,
    this.isRemoteVideo = false,
  });

  final AnchorMediaType type;
  final String? mediaId;
  final String? storagePath;
  final DateTime? storedAt;
  final Uint8List? bytes;
  final String? filePath;
  final Duration? duration;
  final int? frameCount;
  final int? targetFps;
  final int? videoBitrateKbps;
  final String? outputFormat;
  final bool includesUIOverlay;
  final bool includesAudio;
  final int? fileSizeBytes;
  final DateTime? recordingQualityReviewedAt;
  final Map<String, Object?>? arDiagnostics;
  final ARModelAsset? modelAsset;

  /// A video someone else published, kept on the server: [bytes] is only its
  /// cover photo and [mediaId] names it. It is streamed when played and is
  /// never written to this device. Local recordings leave this false.
  final bool isRemoteVideo;

  bool get hasBytes => bytes != null;

  bool get hasFile => filePath != null && filePath!.isNotEmpty;

  bool get hasLocalPayload =>
      hasBytes ||
      hasFile ||
      (type == AnchorMediaType.arModel &&
          modelAsset?.source == ARModelAssetSource.file);

  bool get isStored => mediaId != null && mediaId!.isNotEmpty;

  bool get hasArDiagnostics =>
      arDiagnostics != null && arDiagnostics!.isNotEmpty;

  bool get hasUploadablePayload {
    if (type != AnchorMediaType.arModel) {
      return true;
    }
    if (hasLocalPayload) {
      return true;
    }
    return modelAsset?.source == ARModelAssetSource.file;
  }

  bool get isMetadataOnlyPayload => !hasUploadablePayload;

  ARCaptureDiagnostics? get arCaptureDiagnostics {
    return ARCaptureDiagnostics.tryFromMap(arDiagnostics);
  }

  AnchorLocalPose? get arDiagnosticsLocalSurfacePose {
    final value = arCaptureDiagnostics?.extra['localSurfacePose'] ??
        arDiagnostics?['localSurfacePose'];
    if (value is! Map) {
      return null;
    }
    return AnchorLocalPose.fromMap(Map<String, Object?>.from(value));
  }

  String? get arDiagnosticsLocalSurfacePoseLabel {
    final label = arCaptureDiagnostics?.extra['localSurfacePoseLabel'] ??
        arDiagnostics?['localSurfacePoseLabel'];
    if (label is String && label.trim().isNotEmpty) {
      return label.trim();
    }
    return arDiagnosticsLocalSurfacePose?.surfaceLabel;
  }

  String? get arDiagnosticsLocalSurfacePoseDetailLabel {
    final pose = arDiagnosticsLocalSurfacePose;
    if (pose == null) {
      return null;
    }
    final details = <String>[
      pose.surfaceTypeLabel,
      if (pose.planeId != null && pose.planeId!.trim().isNotEmpty)
        'Plane ${pose.planeId}',
      'Confidence ${(pose.confidence.clamp(0, 1) * 100).toStringAsFixed(0)}%',
    ];
    return details.join(' - ');
  }

  String get typeLabel => type.label;

  String get summaryLabel => '$typeLabel: $detailLabel';

  String get arDiagnosticsSummaryLabel {
    if (!hasArDiagnostics) {
      return 'No AR diagnostics attached';
    }
    return arCaptureDiagnostics?.summaryLabel ?? 'AR diagnostics attached';
  }

  String get detailLabel {
    if (type == AnchorMediaType.arRecording) {
      return '${durationLabel ?? 'Screen recording clip'} - '
          '${frameCountLabel ?? 'frames pending'}';
    }
    if (type == AnchorMediaType.arModel) {
      return modelAssetLabel ?? 'Model asset pending';
    }
    final byteCount = bytes?.lengthInBytes;
    if (byteCount != null) {
      return _formatBytes(byteCount);
    }
    return switch (type) {
      AnchorMediaType.cameraPhoto => 'Captured in camera',
      AnchorMediaType.importedPhoto => 'Imported from library',
      AnchorMediaType.arSnapshot => 'Captured in AR viewer',
      AnchorMediaType.arRecording => 'Screen recording clip',
      AnchorMediaType.arModel => 'Model asset pending',
    };
  }

  String? get modelAssetLabel {
    final asset = modelAsset;
    if (asset == null) {
      final path = filePath?.trim();
      return path == null || path.isEmpty ? null : _basename(path);
    }
    return '${asset.format.name.toUpperCase()} model: ${_basename(asset.path)}';
  }

  String? get modelFormatLabel {
    final asset = modelAsset;
    if (type != AnchorMediaType.arModel || asset == null) {
      return null;
    }
    return '${asset.format.name.toUpperCase()} model';
  }

  String? get modelSourceLabel {
    final asset = modelAsset;
    if (type != AnchorMediaType.arModel || asset == null) {
      return null;
    }
    return switch (asset.source) {
      ARModelAssetSource.flutterAsset => 'Flutter asset',
      ARModelAssetSource.file => 'Local model file',
      ARModelAssetSource.network => 'Network model',
      ARModelAssetSource.bundle => 'Bundled model',
    };
  }

  String? get modelPathLabel {
    if (type != AnchorMediaType.arModel) {
      return null;
    }
    final path = modelAsset?.path.trim() ?? filePath?.trim();
    if (path == null || path.isEmpty) {
      return null;
    }
    return path;
  }

  String? get modelPackageLabel {
    final package = modelAsset?.package?.trim();
    if (type != AnchorMediaType.arModel || package == null || package.isEmpty) {
      return null;
    }
    return package;
  }

  String? get modelFallbackSizeLabel {
    final size = modelAsset?.fallbackSizeMeters;
    if (type != AnchorMediaType.arModel || size == null) {
      return null;
    }
    return '${_formatMeters(size.x)} x ${_formatMeters(size.y)} x '
        '${_formatMeters(size.z)} m';
  }

  String? get modelOriginLabel {
    final asset = modelAsset;
    if (type != AnchorMediaType.arModel || asset == null) {
      return null;
    }
    return asset.centerOrigin ? 'Centered origin' : 'Preserve model origin';
  }

  String? get modelPayloadLabel {
    if (type != AnchorMediaType.arModel) {
      return null;
    }
    return hasUploadablePayload
        ? 'Model file upload required'
        : 'Model metadata only';
  }

  ARModelAssetValidationReport? get modelValidationReport {
    if (type != AnchorMediaType.arModel) {
      return null;
    }
    return modelAsset?.validate();
  }

  String? get modelValidationLabel {
    return modelValidationReport?.summaryLabel;
  }

  List<String> get modelValidationIssueLabels {
    return modelValidationReport?.issueLabels ?? const <String>[];
  }

  ARModelAssetRenderProfile? get modelRenderProfile {
    if (type != AnchorMediaType.arModel) {
      return null;
    }
    return modelAsset?.renderProfile();
  }

  String? get modelRenderProfileLabel {
    return modelRenderProfile?.summaryLabel;
  }

  List<String> get modelRenderProfilePlatformLabels {
    return modelRenderProfile?.platformLabels ?? const <String>[];
  }

  List<String> get modelRenderProfileNoteLabels {
    return modelRenderProfile?.noteLabels ?? const <String>[];
  }

  String? get modelMetadataKeyLabel {
    final metadata = modelAsset?.metadata;
    if (type != AnchorMediaType.arModel ||
        metadata == null ||
        metadata.isEmpty) {
      return null;
    }
    final keys = metadata.keys.where((key) => key.trim().isNotEmpty).toList()
      ..sort();
    if (keys.isEmpty) {
      return null;
    }
    final keyLabel = keys.length == 1 ? 'metadata key' : 'metadata keys';
    return '${keys.length} $keyLabel: ${keys.join(', ')}';
  }

  String? get durationLabel {
    final duration = this.duration;
    if (duration == null) {
      return null;
    }
    final milliseconds = duration.inMilliseconds;
    if (milliseconds < 1000) {
      return '$milliseconds ms';
    }
    return '${(milliseconds / 1000).toStringAsFixed(1)} s';
  }

  String? get frameCountLabel {
    final frameCount = this.frameCount;
    if (frameCount == null) {
      return null;
    }
    return '$frameCount frame${frameCount == 1 ? '' : 's'}';
  }

  String? get actualFpsLabel {
    final actualFps = actualFpsValue;
    if (actualFps == null) {
      return null;
    }
    return '${actualFps.toStringAsFixed(1)} fps captured';
  }

  double? get actualFpsValue {
    final duration = this.duration;
    final frameCount = this.frameCount;
    if (duration == null || frameCount == null || frameCount <= 0) {
      return null;
    }
    final seconds = duration.inMilliseconds / 1000;
    if (seconds <= 0) {
      return null;
    }
    return frameCount / seconds;
  }

  String? get recordingQualityWarningLabel {
    final actualFps = actualFpsValue;
    final target = targetFps;
    if (type != AnchorMediaType.arRecording ||
        actualFps == null ||
        target == null ||
        target <= 0) {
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
    if (type != AnchorMediaType.arRecording ||
        actualFps == null ||
        target == null ||
        target <= 0) {
      return null;
    }
    return 'Captured ${actualFps.toStringAsFixed(1)} of $target fps target';
  }

  String? get recordingQualityReviewLabel {
    if (type != AnchorMediaType.arRecording ||
        recordingQualityWarningLabel == null) {
      return null;
    }
    return recordingQualityReviewedAt == null
        ? 'Quality review pending'
        : 'Quality review accepted';
  }

  bool get needsRecordingQualityReview {
    return type == AnchorMediaType.arRecording &&
        recordingQualityWarningLabel != null &&
        recordingQualityReviewedAt == null;
  }

  String? get recordingQualityReviewedAtLabel {
    final reviewedAt = recordingQualityReviewedAt;
    if (type != AnchorMediaType.arRecording || reviewedAt == null) {
      return null;
    }
    return 'Reviewed ${_formatCaptureTime(reviewedAt)}';
  }

  List<String> get recordingQualitySearchLabels {
    if (recordingQualityWarningLabel == null) {
      return const <String>[];
    }
    return const <String>[
      'quality issue',
      'recording quality issue',
      'fps issue',
    ];
  }

  String? get targetFpsLabel {
    final targetFps = this.targetFps;
    if (targetFps == null || targetFps <= 0) {
      return null;
    }
    return '$targetFps fps target';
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
    return _formatBytes(bytes);
  }

  List<String> get recordingMetadataLabels {
    if (type != AnchorMediaType.arRecording) {
      return const <String>[];
    }
    return <String>[
      if (targetFpsLabel != null) targetFpsLabel!,
      if (actualFpsLabel != null) actualFpsLabel!,
      if (videoBitrateLabel != null) videoBitrateLabel!,
      if (outputFormatLabel != null) outputFormatLabel!,
      includesUIOverlay ? 'AR visual overlay' : 'Raw AR frame',
      includesAudio ? 'Audio on' : 'Silent',
      if (recordingQualityReviewLabel != null) recordingQualityReviewLabel!,
      if (recordingQualityReviewedAtLabel != null)
        recordingQualityReviewedAtLabel!,
      if (fileSizeLabel != null) fileSizeLabel!,
      if (hasArDiagnostics) 'AR diagnostics attached',
    ];
  }

  List<String> get modelMetadataLabels {
    if (type != AnchorMediaType.arModel) {
      return const <String>[];
    }
    return <String>[
      if (modelFormatLabel != null) modelFormatLabel!,
      if (modelSourceLabel != null) modelSourceLabel!,
      if (modelFallbackSizeLabel != null) modelFallbackSizeLabel!,
      if (modelOriginLabel != null) modelOriginLabel!,
      if (modelPayloadLabel != null) modelPayloadLabel!,
      if (modelValidationLabel != null) modelValidationLabel!,
      ...modelValidationIssueLabels,
      if (modelRenderProfileLabel != null) modelRenderProfileLabel!,
      ...modelRenderProfilePlatformLabels,
      ...modelRenderProfileNoteLabels,
      if (modelPackageLabel != null) modelPackageLabel!,
      if (modelMetadataKeyLabel != null) modelMetadataKeyLabel!,
      if (fileSizeLabel != null) fileSizeLabel!,
      if (modelAssetLabel != null) modelAssetLabel!,
    ];
  }

  List<String> get arDiagnosticsMetadataLabels {
    if (!hasArDiagnostics) {
      return const <String>[];
    }
    return <String>[
      ...(arCaptureDiagnostics?.metadataLabels ??
          const <String>['AR diagnostics attached']),
      if (arDiagnosticsLocalSurfacePoseLabel != null)
        'Local surface: $arDiagnosticsLocalSurfacePoseLabel',
      if (arDiagnosticsLocalSurfacePoseDetailLabel != null)
        arDiagnosticsLocalSurfacePoseDetailLabel!,
    ];
  }

  String get searchLabel {
    final labels = <String>{
      typeLabel,
      detailLabel,
      if (durationLabel != null) durationLabel!,
      if (frameCountLabel != null) frameCountLabel!,
      if (recordingQualityWarningLabel != null) recordingQualityWarningLabel!,
      if (recordingQualityDetailLabel != null) recordingQualityDetailLabel!,
      ...recordingQualitySearchLabels,
      ...recordingMetadataLabels,
      ...modelMetadataLabels,
      ...arDiagnosticsMetadataLabels,
    };
    return labels.map((label) => label.toLowerCase()).join(' ');
  }

  bool matchesQuery(String query) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) {
      return false;
    }
    return searchLabel.contains(normalizedQuery);
  }

  AnchorMediaAttachment detached() {
    final bytes = this.bytes;
    if (bytes == null && arDiagnostics == null) {
      return this;
    }
    return AnchorMediaAttachment(
      type: type,
      mediaId: mediaId,
      storagePath: storagePath,
      storedAt: storedAt,
      bytes: bytes == null ? null : Uint8List.fromList(bytes),
      filePath: filePath,
      duration: duration,
      frameCount: frameCount,
      targetFps: targetFps,
      videoBitrateKbps: videoBitrateKbps,
      outputFormat: outputFormat,
      includesUIOverlay: includesUIOverlay,
      includesAudio: includesAudio,
      fileSizeBytes: fileSizeBytes,
      recordingQualityReviewedAt: recordingQualityReviewedAt,
      arDiagnostics: _copyJsonMap(arDiagnostics),
      modelAsset: modelAsset,
    );
  }

  AnchorMediaAttachment markRecordingQualityReviewed(DateTime reviewedAt) {
    return AnchorMediaAttachment(
      type: type,
      mediaId: mediaId,
      storagePath: storagePath,
      storedAt: storedAt,
      bytes: bytes,
      filePath: filePath,
      duration: duration,
      frameCount: frameCount,
      targetFps: targetFps,
      videoBitrateKbps: videoBitrateKbps,
      outputFormat: outputFormat,
      includesUIOverlay: includesUIOverlay,
      includesAudio: includesAudio,
      fileSizeBytes: fileSizeBytes,
      recordingQualityReviewedAt: reviewedAt.toUtc(),
      arDiagnostics: arDiagnostics,
      modelAsset: modelAsset,
    );
  }
}
