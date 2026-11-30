import 'package:jejaku/features/sync/widgets/sync_quality_review_summary.dart';
import 'package:jejaku/features/sync/widgets/sync_queue_filter.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

class SyncQueueFilters extends StatelessWidget {
  const SyncQueueFilters({
    super.key,
    required this.selectedFilter,
    required this.allCount,
    required this.uploadCount,
    required this.mediaCount,
    required this.metadataCount,
    required this.qualityCount,
    required this.pendingQualityReviewCount,
    required this.onUploadMediaPayloads,
    required this.onSyncUploads,
    required this.onSyncMetadataUpdates,
    required this.onAcceptPendingQualityReviews,
    required this.onChanged,
  });

  final SyncQueueFilter selectedFilter;
  final int allCount;
  final int uploadCount;
  final int mediaCount;
  final int metadataCount;
  final int qualityCount;
  final int pendingQualityReviewCount;
  final VoidCallback? onUploadMediaPayloads;
  final VoidCallback? onSyncUploads;
  final VoidCallback? onSyncMetadataUpdates;
  final VoidCallback? onAcceptPendingQualityReviews;
  final ValueChanged<SyncQueueFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<SyncQueueFilter>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: SyncQueueFilter.all,
                label: Text('All'),
              ),
              ButtonSegment(
                value: SyncQueueFilter.uploads,
                label: Text('Uploads'),
              ),
              ButtonSegment(
                value: SyncQueueFilter.media,
                label: Text('Media'),
              ),
              ButtonSegment(
                value: SyncQueueFilter.metadata,
                label: Text('Metadata'),
              ),
              ButtonSegment(
                value: SyncQueueFilter.quality,
                label: Text('Quality'),
              ),
            ],
            selected: {selectedFilter},
            onSelectionChanged: (selection) => onChanged(selection.first),
          ),
        ),
        const SizedBox(height: JzSpacing.sm),
        Text(
          _syncSummaryText,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (selectedFilter == SyncQueueFilter.quality && qualityCount > 0) ...[
          const SizedBox(height: JzSpacing.sm),
          SyncQualityReviewSummary(
            qualityCount: qualityCount,
            pendingQualityReviewCount: pendingQualityReviewCount,
          ),
        ],
        if (selectedFilter == SyncQueueFilter.uploads && uploadCount > 0) ...[
          const SizedBox(height: JzSpacing.sm),
          FilledButton.icon(
            key: const ValueKey('sync_mark_all_uploads_button'),
            onPressed: onSyncUploads,
            icon: const Icon(Icons.cloud_upload_outlined),
            label: Text(_uploadSyncButtonLabel),
          ),
        ],
        if (selectedFilter == SyncQueueFilter.media && mediaCount > 0) ...[
          const SizedBox(height: JzSpacing.sm),
          FilledButton.icon(
            key: const ValueKey('sync_upload_all_media_payloads_button'),
            onPressed: onUploadMediaPayloads,
            icon: const Icon(Icons.perm_media_outlined),
            label: Text(_mediaUploadButtonLabel),
          ),
        ],
        if (selectedFilter == SyncQueueFilter.metadata &&
            metadataCount > 0) ...[
          const SizedBox(height: JzSpacing.sm),
          FilledButton.icon(
            key: const ValueKey('sync_mark_all_metadata_updates_button'),
            onPressed: onSyncMetadataUpdates,
            icon: const Icon(Icons.edit_note),
            label: Text(_metadataSyncButtonLabel),
          ),
        ],
        if (selectedFilter == SyncQueueFilter.quality &&
            pendingQualityReviewCount > 0) ...[
          const SizedBox(height: JzSpacing.sm),
          FilledButton.icon(
            key: const ValueKey('sync_accept_all_quality_reviews_button'),
            onPressed: onAcceptPendingQualityReviews,
            icon: const Icon(Icons.fact_check_outlined),
            label: Text(_qualityReviewButtonLabel),
          ),
        ],
      ],
    );
  }

  String get _syncSummaryText {
    final syncLabel = allCount == 1 ? 'item' : 'items';
    final uploadLabel = uploadCount == 1 ? 'upload' : 'uploads';
    final mediaLabel = mediaCount == 1 ? 'media payload' : 'media payloads';
    final metadataLabel =
        metadataCount == 1 ? 'metadata update' : 'metadata updates';
    final qualityLabel = qualityCount == 1 ? 'quality issue' : 'quality issues';

    return '$allCount sync $syncLabel: $uploadCount $uploadLabel, '
        '$mediaCount $mediaLabel, $metadataCount $metadataLabel, '
        '$qualityCount $qualityLabel';
  }

  String get _metadataSyncButtonLabel {
    final updateLabel = metadataCount == 1 ? 'Update' : 'Updates';
    return 'Mark $metadataCount Metadata $updateLabel Synced';
  }

  String get _uploadSyncButtonLabel {
    final uploadLabel = uploadCount == 1 ? 'Upload' : 'Uploads';
    return 'Mark $uploadCount $uploadLabel Synced';
  }

  String get _mediaUploadButtonLabel {
    final payloadLabel = mediaCount == 1 ? 'Payload' : 'Payloads';
    return 'Upload $mediaCount Media $payloadLabel';
  }

  String get _qualityReviewButtonLabel {
    final reviewLabel = pendingQualityReviewCount == 1 ? 'Review' : 'Reviews';
    return 'Accept $pendingQualityReviewCount Quality $reviewLabel';
  }
}
