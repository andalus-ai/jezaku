import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_memory_rules.dart';
import 'package:jejaku/features/home/services/anchor_spatial_journey_service.dart';
import 'package:jejaku/features/home/states/anchor_memory_controller.dart';
import 'package:jejaku/features/home/states/viewer_location_provider.dart';
import 'package:jejaku/features/sync/models/anchor_media_sync_manifest.dart';
import 'package:jejaku/features/sync/states/anchor_media_upload_queue_provider.dart';

const _journeyRadiusMeters = 100.0;

/// The memories around the viewer as ordered steps of a walk.
final spatialJourneyProvider = Provider<List<AnchorJourneyStep>>((ref) {
  final origin = ref.watch(viewerLocationProvider);
  return const AnchorSpatialJourneyService().stepsFor(
    anchors: ref.watch(nearbyAnchorsProvider),
    originLatitude: origin.latitude,
    originLongitude: origin.longitude,
    useCoordinateDistance: origin.isLive,
    radiusMeters: _journeyRadiusMeters,
  );
});

/// The journey step of one memory, or null when it is not on the journey.
final spatialJourneyStepProvider =
    Provider.family<AnchorJourneyStep?, String>((ref, memoryId) {
  for (final step in ref.watch(spatialJourneyProvider)) {
    if (step.memory.id == memoryId) {
      return step;
    }
  }
  return null;
});

/// Memories that are not synced yet, whatever the reason.
final pendingSyncMemoriesProvider = Provider<List<AnchorMemory>>((ref) {
  return pendingSyncMemories(ref.watch(nearbyAnchorsProvider));
});

/// New captures waiting to be published.
final pendingUploadMemoriesProvider = Provider<List<AnchorMemory>>((ref) {
  return pendingUploadMemories(ref.watch(nearbyAnchorsProvider));
});

/// New captures whose media has not finished uploading.
final pendingMediaUploadMemoriesProvider = Provider<List<AnchorMemory>>((ref) {
  final uploadEntries = ref.watch(anchorMediaUploadQueueProvider);
  return ref
      .watch(pendingUploadMemoriesProvider)
      .where(
        (memory) =>
            memory.hasUploadableMediaPayload &&
            mediaUploadEntryFor(uploadEntries, memory).status !=
                AnchorMediaUploadStatus.uploaded,
      )
      .toList();
});

/// Published memories with a change waiting to reach the service.
final pendingMetadataSyncMemoriesProvider =
    Provider<List<AnchorMemory>>((ref) {
  return pendingMetadataSyncMemories(ref.watch(nearbyAnchorsProvider));
});

/// Reported memories, most reported first.
final moderationQueueProvider = Provider<List<AnchorMemory>>((ref) {
  return moderationQueueOf(ref.watch(nearbyAnchorsProvider));
});

/// Memories that need a calibration review, most pressing first.
final calibrationReviewMemoriesProvider = Provider<List<AnchorMemory>>((ref) {
  return calibrationReviewQueueOf(ref.watch(nearbyAnchorsProvider));
});
