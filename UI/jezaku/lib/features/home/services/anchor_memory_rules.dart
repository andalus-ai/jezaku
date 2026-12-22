import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/models/frame_audience.dart';
import 'package:jejaku/features/home/models/placement_offset.dart';

/// The pure rules behind the anchor memory list: how a local change moves a
/// memory through the sync states, how new captures and moderation actions
/// change a memory, which memories wait for what, and in which order the
/// review queues are shown.
///
/// `AnchorMemoryController` applies these to its state and does the side
/// effects (persisting, uploading, telling the outbox); nothing here touches
/// a provider, a store or the network.

/// [memories] with [change] applied to the one whose id is [memoryId]; every
/// other memory is kept as it is.
List<AnchorMemory> replaceMemory(
  List<AnchorMemory> memories,
  String memoryId,
  AnchorMemory Function(AnchorMemory memory) change,
) {
  return [
    for (final memory in memories)
      if (memory.id == memoryId) change(memory) else memory,
  ];
}

/// A local change leaves an uploading memory uploading and queues the rest.
AnchorSyncStatus syncStatusAfterLocalChange(AnchorSyncStatus status) {
  return switch (status) {
    AnchorSyncStatus.uploading => AnchorSyncStatus.uploading,
    _ => AnchorSyncStatus.queued,
  };
}

/// A local change keeps a new capture a new capture; anything else becomes a
/// metadata update.
AnchorSyncReason syncReasonAfterLocalChange(AnchorSyncReason reason) {
  return switch (reason) {
    AnchorSyncReason.newCapture => AnchorSyncReason.newCapture,
    _ => AnchorSyncReason.metadataUpdate,
  };
}

/// A title of at most 28 characters taken from [caption].
String anchorTitleFromCaption(String caption) {
  if (caption.length <= 28) {
    return caption;
  }
  return '${caption.substring(0, 25)}...';
}

/// A queued, new-capture memory for what the capture flow staged.
///
/// Ids derive from the capture time; two captures within the same millisecond
/// (burst capture, imports, fast devices) must not collide, so the id moves
/// on past every one of [takenIds].
AnchorMemory buildCapturedMemory({
  required Set<String> takenIds,
  required String caption,
  required double radiusMeters,
  required DateTime capturedAt,
  bool isPrivate = false,
  FrameAudience? audience,
  String? ownerId,
  String frameLookId = 'classic',
  int? frameColorValue,
  bool allowComments = true,
  double latitude = -6.9175,
  double longitude = 107.6191,
  double altitudeMeters = 714.2,
  double headingDegrees = 245,
  double pitchDegrees = -2,
  double rollDegrees = 0.4,
  double gpsAccuracyMeters = 3.2,
  double? altitudeAccuracyMeters,
  double? headingSpreadDegrees,
  String? locationLabel,
  String anchorType = 'Hybrid geo/orientation',
  String captureSource = 'GPS + compass + gyro',
  AnchorLocalPose? localPose,
  AnchorMediaAttachment? mediaAttachment,
}) {
  final trimmedCaption = caption.trim();
  final radiusLabel = radiusMeters.round();
  var createdAt = capturedAt.millisecondsSinceEpoch;
  while (takenIds.contains('captured_$createdAt')) {
    createdAt += 1;
  }

  return AnchorMemory(
    id: 'captured_$createdAt',
    title: trimmedCaption.isEmpty
        ? 'New AR memory'
        : anchorTitleFromCaption(trimmedCaption),
    caption: trimmedCaption.isEmpty
        ? 'Captured with a $radiusLabel m anchor radius.'
        : trimmedCaption,
    distanceLabel: '$radiusLabel m radius',
    capturedAgo: 'Just now',
    locationLabel: locationLabel ??
        '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}',
    latitude: latitude,
    longitude: longitude,
    reactions: 0,
    capturedAt: capturedAt,
    captureMetadata: AnchorCaptureMetadata(
      altitudeMeters: altitudeMeters,
      headingDegrees: headingDegrees,
      pitchDegrees: pitchDegrees,
      rollDegrees: rollDegrees,
      gpsAccuracyMeters: gpsAccuracyMeters,
      altitudeAccuracyMeters: altitudeAccuracyMeters,
      headingSpreadDegrees: headingSpreadDegrees,
      anchorType: anchorType,
      captureSource: captureSource,
      localAnchorPose: localPose,
    ),
    mediaAttachment: mediaAttachment?.detached(),
    isPrivate: isPrivate,
    audience: audience,
    ownerId: ownerId,
    frameLookId: frameLookId,
    frameColorValue: frameColorValue,
    allowComments: allowComments,
    syncStatus: AnchorSyncStatus.queued,
    syncReason: AnchorSyncReason.newCapture,
  );
}

/// [edited] is [before] with a change the memory service takes (audience,
/// placement). It waits as "published frame update" until the service has
/// everything, and is synced right away when the edit only put back what the
/// service already holds.
AnchorMemory queuedServerEdit(AnchorMemory before, AnchorMemory edited) {
  return settledMemory(
    edited.copyWith(
      syncStatus: syncStatusAfterLocalChange(before.syncStatus),
      syncReason: before.syncReason == AnchorSyncReason.none
          ? AnchorSyncReason.serverUpdate
          : before.syncReason,
    ),
  );
}

/// A memory whose only waiting changes are ones the service takes is synced
/// once the service holds them all.
AnchorMemory settledMemory(AnchorMemory memory) {
  if (memory.syncReason == AnchorSyncReason.serverUpdate &&
      memory.isUpToDateOnServer) {
    return memory.copyWith(
      syncStatus: AnchorSyncStatus.synced,
      syncReason: AnchorSyncReason.none,
    );
  }
  return memory;
}

/// [memory] flipped between "Only me" and public, queued for the service.
AnchorMemory withAudienceToggled(AnchorMemory memory) {
  return queuedServerEdit(
    memory,
    memory.copyWith(isPrivate: !memory.isPrivate),
  );
}

/// [memory] with the owner's manual position correction, queued for the
/// service. A correction of zero on every axis removes the correction; a real
/// one is stamped [savedAt] and, unless [anchorType] says otherwise, relabels
/// the anchor as manually calibrated.
AnchorMemory withManualCorrection(
  AnchorMemory memory, {
  required double eastMeters,
  required double northMeters,
  required double upMeters,
  required DateTime? savedAt,
  String? anchorType,
}) {
  final hasCorrection = eastMeters != 0 || northMeters != 0 || upMeters != 0;
  return queuedServerEdit(
    memory,
    memory.copyWith(
      captureMetadata: memory.captureMetadata.copyWith(
        correctionEastMeters: eastMeters,
        correctionNorthMeters: northMeters,
        correctionUpMeters: upMeters,
        manualCorrectionSavedAt: savedAt,
        anchorType: anchorType ??
            (hasCorrection
                ? 'Manually calibrated geo anchor'
                : memory.captureMetadata.anchorType),
      ),
    ),
  );
}

/// [memory] with a new AR session pose, queued as a local change.
AnchorMemory withLocalPose(AnchorMemory memory, AnchorLocalPose localPose) {
  return memory.copyWith(
    captureMetadata: memory.captureMetadata.copyWith(
      localAnchorPose: localPose,
    ),
    syncStatus: syncStatusAfterLocalChange(memory.syncStatus),
    syncReason: syncReasonAfterLocalChange(memory.syncReason),
  );
}

/// [memory] with the cloud anchor that now hosts it, queued as a local change.
AnchorMemory withCloudAnchorRecord(
  AnchorMemory memory, {
  required String localAnchorId,
  required String cloudAnchorId,
  DateTime? expiresAt,
}) {
  return memory.copyWith(
    captureMetadata: memory.captureMetadata.copyWith(
      localAnchorId: localAnchorId,
      cloudAnchorId: cloudAnchorId,
      cloudAnchorExpiresAt: expiresAt,
    ),
    syncStatus: syncStatusAfterLocalChange(memory.syncStatus),
    syncReason: syncReasonAfterLocalChange(memory.syncReason),
  );
}

/// [memory] marked as fully synced with nothing waiting.
AnchorMemory syncedMemory(AnchorMemory memory) {
  return memory.copyWith(
    syncStatus: AnchorSyncStatus.synced,
    syncReason: AnchorSyncReason.none,
  );
}

/// [memory] as the outbox published it: synced, with its id on the service
/// and what the service was sent.
AnchorMemory publishedMemory(
  AnchorMemory memory, {
  required String serverMemoryId,
  String? serverFrameLookId,
  FrameAudience? serverAudience,
  PlacementOffset? serverPlacementOffset,
}) {
  return memory.copyWith(
    syncStatus: AnchorSyncStatus.synced,
    syncReason: AnchorSyncReason.none,
    serverMemoryId: serverMemoryId,
    serverFrameLookId: serverFrameLookId,
    serverAudience: serverAudience,
    serverPlacementOffset: serverPlacementOffset,
  );
}

/// [memory] flagged by a report with [reason].
AnchorMemory reportedMemory(AnchorMemory memory, String reason) {
  return memory.copyWith(
    moderationStatus: AnchorModerationStatus.flagged,
    reportReason: reason,
    reportCount: memory.reportCount + 1,
  );
}

/// [memory] approved after review.
AnchorMemory approvedMemory(AnchorMemory memory) {
  return memory.copyWith(
    moderationStatus: AnchorModerationStatus.approved,
    reportReason: 'Reviewed and approved',
  );
}

/// [memory] hidden by moderation, keeping the reason it was reported for.
AnchorMemory hiddenMemory(AnchorMemory memory) {
  return memory.copyWith(
    moderationStatus: AnchorModerationStatus.hidden,
    reportReason: memory.reportReason ?? 'Hidden by moderation',
  );
}

/// Whether [memory] is written to the device store. Sample memories are only
/// kept once the person changed something about them; the ids of the samples
/// are [sampleMemoryIds].
bool shouldPersistMemory(AnchorMemory memory, Set<String> sampleMemoryIds) {
  if (!sampleMemoryIds.contains(memory.id)) {
    return true;
  }
  return memory.syncStatus != AnchorSyncStatus.synced ||
      memory.syncReason != AnchorSyncReason.none ||
      memory.moderationStatus != AnchorModerationStatus.approved ||
      memory.reportCount > 0 ||
      memory.isPrivate ||
      memory.mediaAttachment?.recordingQualityReviewedAt != null ||
      memory.captureMetadata.hasManualCorrection ||
      memory.captureMetadata.hasCloudAnchor;
}

/// Memories that are not synced yet, whatever the reason.
List<AnchorMemory> pendingSyncMemories(List<AnchorMemory> memories) {
  return memories
      .where((memory) => memory.syncStatus != AnchorSyncStatus.synced)
      .toList();
}

/// Not-yet-synced memories that were never published (new captures).
List<AnchorMemory> pendingUploadMemories(List<AnchorMemory> memories) {
  return memories
      .where(
        (memory) =>
            memory.syncStatus != AnchorSyncStatus.synced &&
            memory.syncReason == AnchorSyncReason.newCapture,
      )
      .toList();
}

/// Not-yet-synced memories whose waiting change is an update to what the
/// service already holds.
List<AnchorMemory> pendingMetadataSyncMemories(List<AnchorMemory> memories) {
  return memories
      .where(
        (memory) =>
            memory.syncStatus != AnchorSyncStatus.synced &&
            memory.syncReason.isUpdate,
      )
      .toList();
}

/// Flagged memories, the most reported first and the newest first among
/// equals.
List<AnchorMemory> moderationQueueOf(List<AnchorMemory> memories) {
  final flagged = memories
      .where(
        (memory) => memory.moderationStatus == AnchorModerationStatus.flagged,
      )
      .toList();
  flagged.sort(compareModerationPriority);
  return flagged;
}

/// Memories that need a calibration review and are not hidden, the most
/// pressing first.
List<AnchorMemory> calibrationReviewQueueOf(List<AnchorMemory> memories) {
  final needReview = memories
      .where(
        (memory) =>
            memory.needsCalibrationReview &&
            memory.moderationStatus != AnchorModerationStatus.hidden,
      )
      .toList();
  needReview.sort(compareCalibrationPriority);
  return needReview;
}

/// More reports first, then the newest capture; memories without a capture
/// time come last.
int compareModerationPriority(AnchorMemory a, AnchorMemory b) {
  final reportComparison = b.reportCount.compareTo(a.reportCount);
  if (reportComparison != 0) {
    return reportComparison;
  }
  return _newestFirst(a, b);
}

/// Higher calibration priority first, then more issues, then the newest
/// capture; memories without a capture time come last.
int compareCalibrationPriority(AnchorMemory a, AnchorMemory b) {
  final priorityComparison = b.captureMetadata.calibrationPriorityScore
      .compareTo(a.captureMetadata.calibrationPriorityScore);
  if (priorityComparison != 0) {
    return priorityComparison;
  }

  final issueComparison = b.captureMetadata.calibrationIssueCount
      .compareTo(a.captureMetadata.calibrationIssueCount);
  if (issueComparison != 0) {
    return issueComparison;
  }
  return _newestFirst(a, b);
}

int _newestFirst(AnchorMemory a, AnchorMemory b) {
  final aTime = a.capturedAt;
  final bTime = b.capturedAt;
  if (aTime == null && bTime == null) {
    return 0;
  }
  if (aTime == null) {
    return 1;
  }
  if (bTime == null) {
    return -1;
  }
  return bTime.compareTo(aTime);
}
