import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/sync/models/anchor_media_sync_manifest.dart';

/// Pure presentation rules for the media detail sheet: which rows each section
/// shows, in which order and with which wording. The widgets only draw them,
/// so every rule can be unit tested without pumping a sheet.

/// One labelled value of a detail section.
class MediaDetailRowData {
  const MediaDetailRowData({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;
}

/// The "Media" section: availability, upload state, ids, sizes and, for
/// recordings, quality and encoding.
///
/// [resolvedMedia] (what the stores can actually serve) wins over what the
/// [attachment] claims; [uploadManifest] is null while the upload queue says
/// nothing about this media.
List<MediaDetailRowData> mediaDetailRows({
  required AnchorMediaAttachment attachment,
  required AnchorResolvedMedia? resolvedMedia,
  required AnchorMediaSyncManifest? uploadManifest,
}) {
  final manifest = uploadManifest;
  final uploadErrorMessage = manifest?.errorMessage;
  final mediaId = resolvedMedia?.mediaId ?? attachment.mediaId;
  final storagePath = resolvedMedia?.storagePath ?? attachment.storagePath;
  final storedByteLength = resolvedMedia?.storedByteLength;
  final filePath = attachment.filePath?.trim();
  final encoding = recordingEncodingLabel(attachment);
  final isRecording = attachment.type == AnchorMediaType.arRecording;

  return [
    MediaDetailRowData(
      icon: Icons.info_outline,
      label: 'Availability',
      value: resolvedMedia?.availabilityLabel ??
          attachmentAvailabilityLabel(attachment),
    ),
    if (manifest != null && manifest.requiresUpload)
      MediaDetailRowData(
        icon: mediaUploadIcon(manifest.uploadStatus),
        label: 'Upload',
        value: '${manifest.uploadStatusLabel} - ${manifest.retryLabel}',
      )
    else if (manifest != null)
      const MediaDetailRowData(
        icon: Icons.check_circle_outline,
        label: 'Upload',
        value: 'No media upload needed',
      ),
    if (manifest?.requiresUpload == true && uploadErrorMessage != null)
      MediaDetailRowData(
        icon: Icons.error_outline,
        label: 'Upload issue',
        value: uploadErrorMessage,
      ),
    if (mediaId != null && mediaId.isNotEmpty)
      MediaDetailRowData(
        icon: Icons.tag_outlined,
        label: 'Media ID',
        value: mediaId,
      ),
    if (storagePath != null && storagePath.isNotEmpty)
      MediaDetailRowData(
        icon: Icons.storage_outlined,
        label: 'Storage',
        value: storagePath,
      ),
    if (storedByteLength != null && storedByteLength > 0)
      MediaDetailRowData(
        icon: Icons.data_object_outlined,
        label: 'Stored size',
        value: formatByteLength(storedByteLength),
      ),
    if (filePath != null && filePath.isNotEmpty)
      MediaDetailRowData(
        icon: Icons.video_file_outlined,
        label: 'Source file',
        value: filePath,
      ),
    if (attachment.recordingQualityWarningLabel != null)
      MediaDetailRowData(
        icon: Icons.warning_amber,
        label: 'Quality',
        value: '${attachment.recordingQualityWarningLabel} - '
            '${attachment.recordingQualityDetailLabel}',
      ),
    if (attachment.recordingQualityReviewLabel != null)
      MediaDetailRowData(
        icon: Icons.fact_check_outlined,
        label: 'Quality review',
        value: attachment.recordingQualityReviewLabel!,
      ),
    if (attachment.recordingQualityReviewedAtLabel != null)
      MediaDetailRowData(
        icon: Icons.schedule,
        label: 'Reviewed',
        value: attachment.recordingQualityReviewedAtLabel!,
      ),
    if (attachment.targetFpsLabel != null)
      MediaDetailRowData(
        icon: Icons.speed,
        label: 'Target FPS',
        value: attachment.targetFpsLabel!,
      ),
    if (attachment.actualFpsLabel != null)
      MediaDetailRowData(
        icon: Icons.timeline,
        label: 'Captured FPS',
        value: attachment.actualFpsLabel!,
      ),
    if (encoding != null)
      MediaDetailRowData(
        icon: Icons.movie_creation_outlined,
        label: 'Encoding',
        value: encoding,
      ),
    if (isRecording)
      MediaDetailRowData(
        icon: Icons.view_in_ar,
        label: 'Visual',
        value:
            attachment.includesUIOverlay ? 'AR visual overlay' : 'Raw AR frame',
      ),
    if (isRecording)
      MediaDetailRowData(
        icon: Icons.mic_none,
        label: 'Audio',
        value: attachment.includesAudio ? 'Audio on' : 'Silent',
      ),
    if (attachment.fileSizeLabel != null)
      MediaDetailRowData(
        icon: Icons.data_object_outlined,
        label: 'Recording size',
        value: attachment.fileSizeLabel!,
      ),
  ];
}

/// The "3D Object" section of an AR model: format, source, readiness and
/// render profile. Empty when the attachment carries no model details.
List<MediaDetailRowData> modelDetailRows(AnchorMediaAttachment attachment) {
  return [
    if (attachment.modelFormatLabel != null)
      MediaDetailRowData(
        icon: Icons.view_in_ar_outlined,
        label: 'Format',
        value: attachment.modelFormatLabel!,
      ),
    if (attachment.modelSourceLabel != null)
      MediaDetailRowData(
        icon: Icons.source_outlined,
        label: 'Source',
        value: attachment.modelSourceLabel!,
      ),
    if (attachment.modelPathLabel != null)
      MediaDetailRowData(
        icon: Icons.category_outlined,
        label: 'Asset path',
        value: attachment.modelPathLabel!,
      ),
    if (attachment.modelPackageLabel != null)
      MediaDetailRowData(
        icon: Icons.inventory_outlined,
        label: 'Package',
        value: attachment.modelPackageLabel!,
      ),
    if (attachment.modelFallbackSizeLabel != null)
      MediaDetailRowData(
        icon: Icons.straighten,
        label: 'Fallback size',
        value: attachment.modelFallbackSizeLabel!,
      ),
    if (attachment.modelOriginLabel != null)
      MediaDetailRowData(
        icon: Icons.center_focus_strong_outlined,
        label: 'Origin',
        value: attachment.modelOriginLabel!,
      ),
    if (attachment.modelPayloadLabel != null)
      MediaDetailRowData(
        icon: Icons.cloud_upload_outlined,
        label: 'Sync payload',
        value: attachment.modelPayloadLabel!,
      ),
    if (attachment.modelValidationLabel != null)
      MediaDetailRowData(
        icon: attachment.modelValidationReport?.isValid == true
            ? Icons.verified_outlined
            : Icons.error_outline,
        label: 'Readiness',
        value: attachment.modelValidationLabel!,
      ),
    for (final issueLabel in attachment.modelValidationIssueLabels)
      MediaDetailRowData(
        icon: Icons.tips_and_updates_outlined,
        label: 'Readiness note',
        value: issueLabel,
      ),
    if (attachment.modelRenderProfileLabel != null)
      MediaDetailRowData(
        icon: Icons.view_in_ar_outlined,
        label: 'Render profile',
        value: attachment.modelRenderProfileLabel!,
      ),
    for (final profileLabel in attachment.modelRenderProfilePlatformLabels)
      MediaDetailRowData(
        icon: Icons.devices_outlined,
        label: 'Platform render',
        value: profileLabel,
      ),
    for (final noteLabel in attachment.modelRenderProfileNoteLabels)
      MediaDetailRowData(
        icon: Icons.tips_and_updates_outlined,
        label: 'Render note',
        value: noteLabel,
      ),
    if (attachment.modelMetadataKeyLabel != null)
      MediaDetailRowData(
        icon: Icons.data_object_outlined,
        label: 'Model metadata',
        value: attachment.modelMetadataKeyLabel!,
      ),
  ];
}

/// The "AR Diagnostics" section: the parsed capture diagnostics, or a single
/// "unrecognized payload" row when the stored map cannot be parsed.
List<MediaDetailRowData> arDiagnosticsRows(AnchorMediaAttachment attachment) {
  final capture = attachment.arCaptureDiagnostics;
  final localSurfacePoseLabel = attachment.arDiagnosticsLocalSurfacePoseLabel;
  final localSurfacePoseDetailLabel =
      attachment.arDiagnosticsLocalSurfacePoseDetailLabel;

  return [
    MediaDetailRowData(
      icon: Icons.view_in_ar,
      label: 'Status',
      value: capture?.summaryLabel ?? attachment.arDiagnosticsSummaryLabel,
    ),
    if (capture != null) ...[
      MediaDetailRowData(
        icon: Icons.task_alt,
        label: 'Readiness',
        value: capture.sessionReadinessLabel,
      ),
      MediaDetailRowData(
        icon: Icons.place_outlined,
        label: 'Placement',
        value: capture.nativePlacementStatusLabel,
      ),
      MediaDetailRowData(
        icon: Icons.sensors_outlined,
        label: 'Health',
        value: capture.sessionHealthStatusLabel,
      ),
      if (capture.captureCapabilityLabel != null)
        MediaDetailRowData(
          icon: Icons.verified_outlined,
          label: 'Capture gate',
          value: capture.captureCapabilityLabel!,
        ),
      if (capture.captureReadinessGuidanceLabel != null)
        MediaDetailRowData(
          icon: Icons.tips_and_updates_outlined,
          label: 'Capture hint',
          value: capture.captureReadinessGuidanceLabel!,
        ),
      MediaDetailRowData(
        icon: Icons.sync,
        label: 'Native sync',
        value: capture.syncStatusLabel,
      ),
      if (capture.unsupportedSessionFeatureCountLabel != null)
        MediaDetailRowData(
          icon: Icons.extension_off_outlined,
          label: 'Native limits',
          value: capture.unsupportedSessionFeatureCountLabel!,
        ),
      if (capture.hasNativeSceneFailure)
        const MediaDetailRowData(
          icon: Icons.sync_problem_outlined,
          label: 'Native scene',
          value: 'Native scene sync issue',
        ),
      if (capture.hasCloudAnchorFailures)
        const MediaDetailRowData(
          icon: Icons.cloud_off_outlined,
          label: 'Cloud anchor',
          value: 'Cloud anchor issue',
        ),
      if (localSurfacePoseLabel != null)
        MediaDetailRowData(
          icon: Icons.wallpaper_outlined,
          label: 'Local surface',
          value: localSurfacePoseLabel,
        ),
      if (localSurfacePoseDetailLabel != null)
        MediaDetailRowData(
          icon: Icons.center_focus_strong_outlined,
          label: 'Local pose',
          value: localSurfacePoseDetailLabel,
        ),
    ] else
      const MediaDetailRowData(
        icon: Icons.error_outline,
        label: 'Diagnostics',
        value: 'Unrecognized AR diagnostics payload',
      ),
  ];
}

/// The "Capture" section: where and how the memory was captured.
List<MediaDetailRowData> captureDetailRows(AnchorMemory memory) {
  final metadata = memory.captureMetadata;

  return [
    MediaDetailRowData(
      icon: Icons.place_outlined,
      label: 'Location',
      value: memory.locationLabel,
    ),
    MediaDetailRowData(
      icon: Icons.height,
      label: 'Altitude',
      value: '${metadata.altitudeMeters.toStringAsFixed(1)} m',
    ),
    MediaDetailRowData(
      icon: Icons.navigation,
      label: 'Heading',
      value: metadata.headingLabel,
    ),
    MediaDetailRowData(
      icon: Icons.screen_rotation_alt,
      label: 'Pitch / Roll',
      value: metadata.attitudeLabel,
    ),
    MediaDetailRowData(
      icon: Icons.gps_fixed,
      label: 'Accuracy',
      value: '${metadata.accuracyLabel} - ${metadata.qualityLabel}',
    ),
    MediaDetailRowData(
      icon: Icons.view_in_ar,
      label: 'Anchor',
      value: metadata.anchorType,
    ),
    MediaDetailRowData(
      icon: Icons.sensors_outlined,
      label: 'Source',
      value: metadata.captureSource,
    ),
    MediaDetailRowData(
      icon: Icons.tune,
      label: 'Calibration',
      value: metadata.hasManualCorrection
          ? '${metadata.manualCorrectionOffsetLabel}. '
              '${metadata.manualCorrectionSavedLabel}'
          : metadata.calibrationReasonLabel,
    ),
    MediaDetailRowData(
      icon: Icons.cloud_outlined,
      label: 'Cloud anchor',
      value: metadata.cloudAnchorStatusLabel(),
    ),
    MediaDetailRowData(
      icon: Icons.schedule,
      label: 'Captured',
      value: memory.capturedTimelineLabel,
    ),
  ];
}

/// How the sheet words whether the media itself can be shown, used when the
/// resolver has no answer of its own.
String attachmentAvailabilityLabel(AnchorMediaAttachment attachment) {
  if (attachment.hasBytes) {
    return 'Preview attached';
  }
  if (attachment.hasFile) {
    return 'File-backed media';
  }
  if (attachment.isStored) {
    return 'Stored media';
  }
  return 'Media pending';
}

/// The icon of an upload state in the "Upload" row.
IconData mediaUploadIcon(AnchorMediaUploadStatus status) {
  return switch (status) {
    AnchorMediaUploadStatus.queued => Icons.cloud_queue,
    AnchorMediaUploadStatus.uploading => Icons.sync,
    AnchorMediaUploadStatus.uploaded => Icons.cloud_done,
    AnchorMediaUploadStatus.failed => Icons.error_outline,
  };
}

/// Output format and bitrate of a recording joined for one row, or null when
/// neither is known.
String? recordingEncodingLabel(AnchorMediaAttachment attachment) {
  final labels = <String>[
    if (attachment.outputFormatLabel != null) attachment.outputFormatLabel!,
    if (attachment.videoBitrateLabel != null) attachment.videoBitrateLabel!,
  ];
  if (labels.isEmpty) {
    return null;
  }
  return labels.join(' - ');
}

/// A byte count as B, KB or MB with one decimal.
String formatByteLength(int byteLength) {
  if (byteLength < 1024) {
    return '$byteLength B';
  }
  final kib = byteLength / 1024;
  if (kib < 1024) {
    return '${kib.toStringAsFixed(1)} KB';
  }
  return '${(kib / 1024).toStringAsFixed(1)} MB';
}
