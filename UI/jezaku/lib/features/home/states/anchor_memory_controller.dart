import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/models/frame_audience.dart';
import 'package:jejaku/features/home/models/placement_offset.dart';
import 'package:jejaku/features/home/services/anchor_media_repository.dart';
import 'package:jejaku/features/home/services/anchor_memory_rules.dart';
import 'package:jejaku/features/home/services/anchor_memory_store.dart';
import 'package:jejaku/features/home/services/sample_anchor_service.dart';
import 'package:jejaku/features/home/states/sample_data_provider.dart';
import 'package:jejaku/features/sync/states/anchor_media_upload_queue_provider.dart';
import 'package:jejaku/features/sync/states/frame_outbox_controller.dart';
import 'package:jejaku/features/sync/states/frame_outbox_providers.dart';

final _sampleMemoryIds = const SampleAnchorService()
    .nearbyAnchors()
    .map((memory) => memory.id)
    .toSet();

/// Every memory on this device: the captured ones from the store, then the
/// samples when they are enabled.
final nearbyAnchorsProvider =
    NotifierProvider<AnchorMemoryController, List<AnchorMemory>>(
  AnchorMemoryController.new,
);

/// Applies changes to the memory list and does their side effects: saving to
/// the device store, queueing media uploads and telling the frame outbox.
///
/// How a change moves a memory through the sync and moderation states is
/// decided by the pure rules in `services/anchor_memory_rules.dart`.
class AnchorMemoryController extends Notifier<List<AnchorMemory>> {
  @override
  List<AnchorMemory> build() {
    final storedMemories =
        ref.watch(anchorMemoryStoreProvider).loadCapturedMemories();
    final samples = ref.watch(sampleDataEnabledProvider)
        ? const SampleAnchorService().nearbyAnchors()
        : const <AnchorMemory>[];
    return [
      ...storedMemories,
      for (final sample in samples)
        if (!storedMemories.any((memory) => memory.id == sample.id)) sample,
    ];
  }

  AnchorMemory addCapturedMemory({
    required String caption,
    required double radiusMeters,
    bool isPrivate = false,
    FrameAudience? audience,
    String? ownerId,
    String frameLookId = 'classic',
    int? frameColorValue,
    bool allowComments = true,
    DateTime? capturedAt,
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
    final resolvedCapturedAt = capturedAt ?? DateTime.now();
    final memory = buildCapturedMemory(
      takenIds: {for (final existing in state) existing.id},
      caption: caption,
      radiusMeters: radiusMeters,
      capturedAt: resolvedCapturedAt,
      isPrivate: isPrivate,
      audience: audience,
      ownerId: ownerId,
      frameLookId: frameLookId,
      frameColorValue: frameColorValue,
      allowComments: allowComments,
      latitude: latitude,
      longitude: longitude,
      altitudeMeters: altitudeMeters,
      headingDegrees: headingDegrees,
      pitchDegrees: pitchDegrees,
      rollDegrees: rollDegrees,
      gpsAccuracyMeters: gpsAccuracyMeters,
      altitudeAccuracyMeters: altitudeAccuracyMeters,
      headingSpreadDegrees: headingSpreadDegrees,
      locationLabel: locationLabel,
      anchorType: anchorType,
      captureSource: captureSource,
      localPose: localPose,
      mediaAttachment: mediaAttachment,
    );

    state = [memory, ...state];
    if (memory.hasUploadableMediaPayload) {
      ref
          .read(anchorMediaUploadQueueProvider.notifier)
          .queueMedia(memory, queuedAt: resolvedCapturedAt);
    }
    _persistLocalMemories();
    // Sends the frame to the server when this build has one; otherwise a
    // no-op and the frame simply stays on the device.
    unawaited(
      ref.read(frameOutboxControllerProvider.notifier).enqueue(memory.id),
    );
    return memory;
  }

  void deleteMemory(String memoryId) {
    AnchorMemory? deletedMemory;
    final remainingMemories = <AnchorMemory>[];

    for (final memory in state) {
      if (memory.id == memoryId) {
        deletedMemory = memory;
      } else {
        remainingMemories.add(memory);
      }
    }

    if (deletedMemory == null) {
      return;
    }

    state = remainingMemories;
    _releaseDeletedMediaIfUnused(deletedMemory, remainingMemories);
    _persistLocalMemories();
    _deleteOnServer(deletedMemory);
  }

  /// A frame that reached the service has to be removed there too. The
  /// deletion is kept until the service confirms it, so deleting offline works.
  void _deleteOnServer(AnchorMemory deleted) {
    final serverId = deleted.serverMemoryId;
    final deletions = ref.read(frameDeletionSyncerProvider);
    if (serverId == null || deletions == null) {
      return;
    }
    unawaited(() async {
      await deletions.record(serverMemoryId: serverId, ownerId: deleted.ownerId);
      if (ref.mounted) {
        await ref.read(frameOutboxControllerProvider.notifier).syncDeletions();
      }
    }());
  }

  void _releaseDeletedMediaIfUnused(
    AnchorMemory deletedMemory,
    List<AnchorMemory> remainingMemories,
  ) {
    final attachment = deletedMemory.mediaAttachment;
    if (attachment == null) {
      return;
    }

    final mediaId = attachment.mediaId?.trim();
    final mediaStillReferenced = mediaId != null &&
        mediaId.isNotEmpty &&
        remainingMemories.any(
          (memory) => memory.mediaAttachment?.mediaId?.trim() == mediaId,
        );
    if (mediaStillReferenced) {
      return;
    }

    ref.read(anchorMediaUploadQueueProvider.notifier).removeMedia(
          deletedMemory,
        );
    if (mediaId != null && mediaId.isNotEmpty) {
      ref.read(anchorMediaRepositoryProvider).removeMedia(mediaId);
    }
  }

  /// Flips a frame between "Only me" and public. For a frame that is already
  /// published the change is sent to the service (now, or on a later pass when
  /// offline) and the frame shows as waiting until then.
  void togglePrivacy(String memoryId) {
    _change(memoryId, withAudienceToggled);
    unawaited(ref.read(frameOutboxControllerProvider.notifier).syncDetails());
  }

  /// Changes how a frame looks. A look change is cosmetic: it does not queue
  /// the frame for upload. For a frame that is already published the new look
  /// is sent to the service (now, or on a later pass when offline).
  void updateFrameStyle({
    required String memoryId,
    required String lookId,
    int? colorValue,
  }) {
    _change(
      memoryId,
      (memory) =>
          memory.copyWith(frameLookId: lookId, frameColorValue: colorValue),
    );
    unawaited(ref.read(frameOutboxControllerProvider.notifier).syncLooks());
  }

  /// Saves the owner's manual correction of where a frame hangs. For a
  /// published frame the corrected position is sent to the service (now, or on
  /// a later pass when offline), so other people see the frame where it was
  /// moved to.
  void updateManualCorrection({
    required String memoryId,
    required double eastMeters,
    required double northMeters,
    required double upMeters,
    DateTime? correctedAt,
    String? anchorType,
  }) {
    final hasCorrection = eastMeters != 0 || northMeters != 0 || upMeters != 0;
    final savedAt = hasCorrection ? correctedAt ?? DateTime.now() : null;

    _change(
      memoryId,
      (memory) => withManualCorrection(
        memory,
        eastMeters: eastMeters,
        northMeters: northMeters,
        upMeters: upMeters,
        savedAt: savedAt,
        anchorType: anchorType,
      ),
    );
    unawaited(ref.read(frameOutboxControllerProvider.notifier).syncDetails());
  }

  /// Replaces the AR session pose of [memoryId], e.g. after the user re-hung
  /// the frame on a wall in the current AR session. The pose is only meaningful
  /// in the session that captured it (see `LocalPoseValidity`).
  void updateLocalPose({
    required String memoryId,
    required AnchorLocalPose localPose,
  }) {
    _change(memoryId, (memory) => withLocalPose(memory, localPose));
  }

  void markMemorySynced(String memoryId) {
    _change(memoryId, syncedMemory);
  }

  bool markRecordingQualityReviewed(
    String memoryId, {
    DateTime? reviewedAt,
  }) {
    var didUpdate = false;
    String? reviewedMediaId;
    final resolvedReviewedAt = (reviewedAt ?? DateTime.now()).toUtc();

    state = [
      for (final memory in state)
        if (memory.id == memoryId &&
            memory.mediaAttachment?.needsRecordingQualityReview == true)
          () {
            didUpdate = true;
            final updatedAttachment = memory.mediaAttachment!
                .markRecordingQualityReviewed(resolvedReviewedAt);
            reviewedMediaId = updatedAttachment.mediaId;
            return memory.copyWith(
              mediaAttachment: updatedAttachment,
              syncStatus: syncStatusAfterLocalChange(memory.syncStatus),
              syncReason: syncReasonAfterLocalChange(memory.syncReason),
            );
          }()
        else
          memory,
    ];

    if (didUpdate) {
      final mediaId = reviewedMediaId?.trim();
      if (mediaId != null && mediaId.isNotEmpty) {
        ref.read(anchorMediaRepositoryProvider).markRecordingQualityReviewed(
              mediaId,
              resolvedReviewedAt,
            );
      }
      _persistLocalMemories();
    }
    return didUpdate;
  }

  void attachCloudAnchorRecord({
    required String memoryId,
    required String localAnchorId,
    required String cloudAnchorId,
    DateTime? expiresAt,
  }) {
    _change(
      memoryId,
      (memory) => withCloudAnchorRecord(
        memory,
        localAnchorId: localAnchorId,
        cloudAnchorId: cloudAnchorId,
        expiresAt: expiresAt,
      ),
    );
  }

  void retryMemorySync(String memoryId) {
    _change(
      memoryId,
      (memory) => memory.copyWith(syncStatus: AnchorSyncStatus.queued),
    );
  }

  /// The outbox published this frame: it is synced, and remembers its id on
  /// the service and the look the service was sent with.
  void markMemoryPublished(
    String memoryId, {
    required String serverMemoryId,
    String? serverFrameLookId,
    FrameAudience? serverAudience,
    PlacementOffset? serverPlacementOffset,
  }) {
    _change(
      memoryId,
      (memory) => publishedMemory(
        memory,
        serverMemoryId: serverMemoryId,
        serverFrameLookId: serverFrameLookId,
        serverAudience: serverAudience,
        serverPlacementOffset: serverPlacementOffset,
      ),
    );
  }

  /// The service now holds [lookId] for this frame.
  void markFrameLookSynced(String memoryId, String lookId) {
    _change(
      memoryId,
      (memory) => memory.copyWith(serverFrameLookId: lookId),
    );
  }

  /// The service now holds [audience] for this frame. When that is what the
  /// frame says and it was the only change waiting, the frame is synced.
  void markFrameAudienceSynced(String memoryId, FrameAudience audience) {
    _change(
      memoryId,
      (memory) => settledMemory(memory.copyWith(serverAudience: audience)),
    );
  }

  /// The service now holds the frame moved by [offset]. When that is what the
  /// frame says and nothing else waits, the frame is synced.
  void markFramePlacementSynced(String memoryId, PlacementOffset offset) {
    _change(
      memoryId,
      (memory) => settledMemory(memory.copyWith(serverPlacementOffset: offset)),
    );
  }

  /// Shows that sending this frame failed and needs the person to decide.
  void markMemorySyncFailed(String memoryId) {
    var changed = false;
    state = [
      for (final memory in state)
        if (memory.id == memoryId &&
            memory.syncStatus != AnchorSyncStatus.synced &&
            memory.syncStatus != AnchorSyncStatus.failed)
          () {
            changed = true;
            return memory.copyWith(syncStatus: AnchorSyncStatus.failed);
          }()
        else
          memory,
    ];
    if (changed) {
      _persistLocalMemories();
    }
  }

  void markAllPendingSynced() {
    state = [
      for (final memory in state)
        if (memory.syncStatus == AnchorSyncStatus.synced)
          memory
        else
          syncedMemory(memory),
    ];
    _persistLocalMemories();
  }

  void reportMemory({
    required String memoryId,
    required String reason,
  }) {
    _change(memoryId, (memory) => reportedMemory(memory, reason));
  }

  void approveMemory(String memoryId) {
    _change(memoryId, approvedMemory);
  }

  void hideMemory(String memoryId) {
    _change(memoryId, hiddenMemory);
  }

  /// Applies [change] to the memory with [memoryId] and saves the list.
  void _change(String memoryId, AnchorMemory Function(AnchorMemory) change) {
    state = replaceMemory(state, memoryId, change);
    _persistLocalMemories();
  }

  void _persistLocalMemories() {
    ref.read(anchorMemoryStoreProvider).saveCapturedMemories(
      [
        for (final memory in state)
          if (shouldPersistMemory(memory, _sampleMemoryIds)) memory,
      ],
    );
  }
}
