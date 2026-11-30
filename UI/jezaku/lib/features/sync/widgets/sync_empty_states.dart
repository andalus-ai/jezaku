import 'package:jejaku/features/sync/models/anchor_sync_delivery_log.dart';
import 'package:jejaku/features/sync/widgets/sync_delivery_ledger_panel.dart';
import 'package:jejaku/features/sync/widgets/sync_queue_filter.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzEmptyState, JzSpacing;
import 'package:material_ui/material_ui.dart';

class FilteredEmptySyncState extends StatelessWidget {
  const FilteredEmptySyncState({
    super.key,
    required this.filter});

  final SyncQueueFilter filter;

  @override
  Widget build(BuildContext context) {
    return JzEmptyState(
      icon: Icon(_emptyIcon),
      title: _emptyTitle,
      description: _emptyMessage,
    );
  }

  IconData get _emptyIcon {
    return switch (filter) {
      SyncQueueFilter.all => Icons.cloud_done,
      SyncQueueFilter.uploads => Icons.cloud_upload_outlined,
      SyncQueueFilter.media => Icons.perm_media_outlined,
      SyncQueueFilter.metadata => Icons.edit_note,
      SyncQueueFilter.quality => Icons.warning_amber_rounded,
    };
  }

  String get _emptyTitle {
    return switch (filter) {
      SyncQueueFilter.all => 'All memories synced',
      SyncQueueFilter.uploads => 'No uploads pending',
      SyncQueueFilter.media => 'No media uploads pending',
      SyncQueueFilter.metadata => 'No metadata updates pending',
      SyncQueueFilter.quality => 'No quality issues pending',
    };
  }

  String get _emptyMessage {
    return switch (filter) {
      SyncQueueFilter.all =>
        'Offline captures and metadata changes will appear here until sync completes.',
      SyncQueueFilter.uploads =>
        'New captures are synced. Metadata changes may still be waiting.',
      SyncQueueFilter.media =>
        'Photo and AR screen recording payloads are synced.',
      SyncQueueFilter.metadata =>
        'Local edits are synced. New captures may still be waiting.',
      SyncQueueFilter.quality =>
        'Low and reduced-FPS recordings will appear here before sync.',
    };
  }
}

class EmptySyncState extends StatelessWidget {
  const EmptySyncState({
    super.key,
    required this.deliveryEntries,
    required this.onClearDeliveryLog,
  });

  final List<AnchorSyncDeliveryEntry> deliveryEntries;
  final VoidCallback onClearDeliveryLog;

  @override
  Widget build(BuildContext context) {
    const content = JzEmptyState(
      icon: Icon(Icons.cloud_done),
      title: 'All memories synced',
      description:
          'Offline captures and metadata changes will appear here until sync completes.',
    );

    if (deliveryEntries.isEmpty) {
      return content;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
      children: [
        content,
        const SizedBox(height: JzSpacing.lg),
        SyncDeliveryLedgerPanel(
          entries: deliveryEntries,
          onClear: onClearDeliveryLog,
        ),
      ],
    );
  }
}
