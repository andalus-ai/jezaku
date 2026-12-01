import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_geo_service.dart';
import 'package:jejaku/features/home/services/anchor_media_resolver.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jejaku/features/virtual_wall/models/wall_trail_preview.dart';
import 'package:jejaku/features/virtual_wall/states/wall_providers.dart';

/// Pure presentation rules for the memory detail screen: labels, icons and the
/// derived lists its cards show. Keeping them out of the widgets lets them be
/// unit tested without pumping a screen.

/// The memory with [memoryId], or null when it is not in [memories].
AnchorMemory? findMemoryById(List<AnchorMemory> memories, String memoryId) {
  for (final memory in memories) {
    if (memory.id == memoryId) {
      return memory;
    }
  }
  return null;
}

/// The icon for a memory's sync state, used by both the status chip and the
/// timeline so they never disagree.
IconData memorySyncIcon(AnchorMemory memory) {
  if (memory.syncStatus == AnchorSyncStatus.synced) {
    return Icons.cloud_done;
  }
  if (memory.syncReason.isUpdate) {
    return Icons.edit_note;
  }
  if (memory.syncStatus == AnchorSyncStatus.failed) {
    return Icons.cloud_off_outlined;
  }
  return Icons.cloud_upload_outlined;
}

/// The moderation line of the timeline: status, then report count and reason
/// when the memory has been reported.
String moderationTimelineLabel(AnchorMemory memory) {
  final reportLabel = memory.reportCountLabel;
  final reason = memory.reportReason?.trim();
  if (memory.reportCount > 0 && reason != null && reason.isNotEmpty) {
    return '${memory.moderationStatus.label} - $reportLabel - $reason';
  }
  if (memory.reportCount > 0) {
    return '${memory.moderationStatus.label} - $reportLabel';
  }
  return memory.moderationStatus.label;
}

/// The recording-quality row of the timeline.
class RecordingQualityTimelineEvent {
  const RecordingQualityTimelineEvent({
    required this.label,
    required this.needsAttention,
  });

  final String label;

  /// True while a captured recording still waits for its quality review to be
  /// accepted.
  final bool needsAttention;
}

/// The quality-review event for [attachment], or null when it is not an AR
/// recording.
RecordingQualityTimelineEvent? recordingQualityTimelineEvent(
  AnchorMediaAttachment? attachment,
) {
  if (attachment?.type != AnchorMediaType.arRecording) {
    return null;
  }
  final qualityReviewLabel = attachment!.recordingQualityReviewLabel;
  final reviewedAtLabel = attachment.recordingQualityReviewedAtLabel;
  if (qualityReviewLabel != null) {
    return RecordingQualityTimelineEvent(
      label: [
        qualityReviewLabel,
        if (reviewedAtLabel != null) reviewedAtLabel,
      ].join(' - '),
      needsAttention: attachment.recordingQualityReviewedAt == null,
    );
  }
  return RecordingQualityTimelineEvent(
    label: 'Ready to publish - '
        '${attachment.recordingQualityDetailLabel ?? 'Profile captured'}',
    needsAttention: false,
  );
}

/// What the media card says about the attachment before the repository has
/// resolved it.
String mediaAttachmentAvailabilityLabel(AnchorMediaAttachment attachment) {
  if (attachment.hasBytes) {
    return 'Preview attached';
  }
  if (attachment.isStored) {
    return 'Preview cache missing';
  }
  return 'Media pending';
}

/// The icon beside the availability line of the media card.
IconData mediaAvailabilityIcon(AnchorResolvedMedia? resolvedMedia) {
  if (resolvedMedia?.hasCachedPreview == true) {
    return Icons.cloud_done_outlined;
  }
  if (resolvedMedia?.isPreviewCacheMissing == true) {
    return Icons.cloud_off_outlined;
  }
  return Icons.info_outline;
}

/// "812 B stored", "3.4 KB stored" or "1.2 MB stored".
String formatMediaByteLength(int byteLength) {
  if (byteLength < 1024) {
    return '$byteLength B stored';
  }
  final kib = byteLength / 1024;
  if (kib < 1024) {
    return '${kib.toStringAsFixed(1)} KB stored';
  }
  return '${(kib / 1024).toStringAsFixed(1)} MB stored';
}

/// "1 linked wall" / "3 linked walls".
String linkedWallCountLabel(int count) =>
    '$count linked wall${count == 1 ? '' : 's'}';

/// Another memory seen from the memory being viewed: how far and which way.
class NearbyAnchorContext {
  const NearbyAnchorContext({
    required this.memory,
    required this.distanceMeters,
    required this.bearingDegrees,
    required this.directionLabel,
  });

  final AnchorMemory memory;
  final double distanceMeters;
  final double bearingDegrees;
  final String directionLabel;

  String get distanceLabel {
    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }
}

/// The [limit] memories closest to [current], nearest first. [current] itself
/// is never listed.
List<NearbyAnchorContext> nearbyAnchorsFor(
  AnchorMemory current,
  List<AnchorMemory> memories, {
  int limit = 3,
  AnchorGeoService geoService = const AnchorGeoService(),
}) {
  final candidates = [
    for (final memory in memories)
      if (memory.id != current.id)
        _nearbyAnchorFor(current, memory, geoService),
  ];

  candidates.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
  return candidates.take(limit).toList();
}

NearbyAnchorContext _nearbyAnchorFor(
  AnchorMemory current,
  AnchorMemory memory,
  AnchorGeoService geoService,
) {
  final bearingDegrees = geoService.bearingDegrees(
    current.latitude,
    current.longitude,
    memory.latitude,
    memory.longitude,
  );

  return NearbyAnchorContext(
    memory: memory,
    distanceMeters: geoService.distanceBetweenMeters(
      current.latitude,
      current.longitude,
      memory.latitude,
      memory.longitude,
    ),
    bearingDegrees: bearingDegrees,
    directionLabel: geoService.directionFromBearing(bearingDegrees),
  );
}

/// The trail started from a virtual wall linked to [focusedMemory].
///
/// Stops follow the shortest order from the viewer's position when it is
/// known; when no linked memory can be resolved the wall's own order is used.
ARTrailSession wallTrailSessionFor({
  required ARWall wall,
  required AnchorMemory focusedMemory,
  required List<AnchorMemory> memories,
  double? originLatitude,
  double? originLongitude,
}) {
  final trailPreview = wallTrailPreviewFor(
    linkedWallMemories(wall, memories),
    originLatitude: originLatitude,
    originLongitude: originLongitude,
    optimizeFromOrigin: true,
  );
  final trailMemoryIds = trailPreview?.orderedMemoryIds ?? wall.linkedMemoryIds;

  return ARTrailSession.fromMemoryIds(
    title: '${wall.title} trail',
    memoryIds: trailMemoryIds,
    source: ARTrailSource.memoryDetails,
    focusedMemoryId:
        trailMemoryIds.contains(focusedMemory.id) ? focusedMemory.id : null,
    sourceWallId: wall.id,
  );
}
