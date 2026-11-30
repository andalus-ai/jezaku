import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';
import 'package:jejaku/features/sync/services/anchor_sync_coordinator.dart';
import 'package:jejaku/features/sync/services/local_first_sync_runtime.dart';
import 'package:jejaku/features/sync/states/anchor_sync_delivery_log_provider.dart';
import 'package:jejaku/features/sync/widgets/local_first_sync_banner.dart';
import 'package:jejaku/features/sync/widgets/pending_deletions_notice.dart';
import 'package:jejaku/features/sync/widgets/sync_delivery_ledger_panel.dart';
import 'package:jejaku/features/sync/widgets/sync_empty_states.dart';
import 'package:jejaku/features/sync/widgets/sync_memory_card.dart';
import 'package:jejaku/features/sync/widgets/sync_queue_filter.dart';
import 'package:jejaku/features/sync/widgets/sync_queue_filters.dart';
import 'package:material_ui/material_ui.dart';

class SyncQueueScreen extends ConsumerStatefulWidget {
  const SyncQueueScreen({super.key});

  @override
  ConsumerState<SyncQueueScreen> createState() => _SyncQueueScreenState();
}

class _SyncQueueScreenState extends ConsumerState<SyncQueueScreen> {
  SyncQueueFilter _selectedFilter = SyncQueueFilter.all;

  @override
  Widget build(BuildContext context) {
    final pendingMemories = ref.watch(pendingSyncMemoriesProvider);
    final uploadMemories = ref.watch(pendingUploadMemoriesProvider);
    final mediaMemories = ref.watch(pendingMediaUploadMemoriesProvider);
    final metadataMemories = ref.watch(pendingMetadataSyncMemoriesProvider);
    final qualityMemories = pendingMemories
        .where((memory) => hasRecordingQualityIssue(memory))
        .toList();
    final pendingQualityReviewMemories = qualityMemories
        .where(
          (memory) =>
              memory.mediaAttachment?.needsRecordingQualityReview == true,
        )
        .toList();
    final syncRuntime = ref.watch(localFirstSyncRuntimeProvider);
    final deliveryEntries = ref.watch(anchorSyncDeliveryLogProvider);
    final filteredMemories = switch (_selectedFilter) {
      SyncQueueFilter.all => pendingMemories,
      SyncQueueFilter.uploads => uploadMemories,
      SyncQueueFilter.media => mediaMemories,
      SyncQueueFilter.metadata => metadataMemories,
      SyncQueueFilter.quality => qualityMemories,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync Queue'),
        actions: [
          if (pendingMemories.isNotEmpty)
            TextButton(
              onPressed: () => _syncAll(
                context,
                pendingMemories,
              ),
              child: const Text('Sync All'),
            ),
        ],
      ),
      body: Column(
        children: [
          // Frames deleted here that the server still has, whatever else
          // is (or is not) waiting.
          const PendingDeletionsNotice(),
          Expanded(
            child: pendingMemories.isEmpty
                ? EmptySyncState(
                    deliveryEntries: deliveryEntries,
                    onClearDeliveryLog: _clearDeliveryLog,
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: LocalFirstSyncBanner(
                          runtime: syncRuntime,
                          pendingCount: pendingMemories.length,
                        ),
                      ),
                      if (deliveryEntries.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          child: SyncDeliveryLedgerPanel(
                            entries: deliveryEntries,
                            onClear: _clearDeliveryLog,
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: SyncQueueFilters(
                          selectedFilter: _selectedFilter,
                          allCount: pendingMemories.length,
                          uploadCount: uploadMemories.length,
                          mediaCount: mediaMemories.length,
                          metadataCount: metadataMemories.length,
                          qualityCount: qualityMemories.length,
                          pendingQualityReviewCount:
                              pendingQualityReviewMemories.length,
                          onUploadMediaPayloads: mediaMemories.isEmpty
                              ? null
                              : () => _uploadMediaPayloads(
                                    context,
                                    mediaMemories,
                                  ),
                          onSyncUploads: uploadMemories.isEmpty
                              ? null
                              : () => _markUploadsSynced(
                                    context,
                                    uploadMemories,
                                  ),
                          onSyncMetadataUpdates: metadataMemories.isEmpty
                              ? null
                              : () => _markMetadataUpdatesSynced(
                                    context,
                                    metadataMemories,
                                  ),
                          onAcceptPendingQualityReviews:
                              pendingQualityReviewMemories.isEmpty
                                  ? null
                                  : () => _acceptPendingQualityReviews(
                                        context,
                                        pendingQualityReviewMemories,
                                      ),
                          onChanged: (filter) {
                            setState(() {
                              _selectedFilter = filter;
                            });
                          },
                        ),
                      ),
                      Expanded(
                        child: filteredMemories.isEmpty
                            ? FilteredEmptySyncState(filter: _selectedFilter)
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                                itemCount: filteredMemories.length,
                                itemBuilder: (context, index) {
                                  final memory = filteredMemories[index];
                                  return SyncMemoryCard(memory: memory);
                                },
                              ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  void _syncAll(
    BuildContext context,
    List<AnchorMemory> pendingMemories,
  ) {
    _showOutcome(
      context,
      ref.read(anchorSyncCoordinatorProvider).syncAll(pendingMemories),
    );
  }

  void _uploadMediaPayloads(
    BuildContext context,
    List<AnchorMemory> mediaMemories,
  ) {
    _showOutcome(
      context,
      ref
          .read(anchorSyncCoordinatorProvider)
          .uploadMediaPayloads(mediaMemories),
    );
  }

  void _markUploadsSynced(
    BuildContext context,
    List<AnchorMemory> uploadMemories,
  ) {
    _showOutcome(
      context,
      ref.read(anchorSyncCoordinatorProvider).markUploadsSynced(uploadMemories),
    );
  }

  void _markMetadataUpdatesSynced(
    BuildContext context,
    List<AnchorMemory> metadataMemories,
  ) {
    _showOutcome(
      context,
      ref
          .read(anchorSyncCoordinatorProvider)
          .markMetadataUpdatesSynced(metadataMemories),
    );
  }

  void _acceptPendingQualityReviews(
    BuildContext context,
    List<AnchorMemory> memories,
  ) {
    final controller = ref.read(nearbyAnchorsProvider.notifier);
    final reviewedAt = DateTime.now().toUtc();
    var acceptedCount = 0;
    for (final memory in memories) {
      final didUpdate = controller.markRecordingQualityReviewed(
        memory.id,
        reviewedAt: reviewedAt,
      );
      if (didUpdate) {
        acceptedCount += 1;
      }
    }

    final reviewLabel = acceptedCount == 1 ? 'review' : 'reviews';
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            acceptedCount == 0
                ? 'Recording quality reviews are already current.'
                : '$acceptedCount recording quality $reviewLabel accepted.',
          ),
        ),
      );
  }

  void _showOutcome(BuildContext context, AnchorSyncOutcome outcome) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(outcome.message),
        ),
      );
  }

  void _clearDeliveryLog() {
    ref.read(anchorSyncDeliveryLogProvider.notifier).clear();
  }
}
