import 'package:jejaku/features/sync/models/anchor_sync_delivery_log.dart';
import 'package:jejaku/features/sync/widgets/sync_metadata_pill.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class SyncDeliveryLedgerPanel extends StatelessWidget {
  const SyncDeliveryLedgerPanel({
    super.key,
    required this.entries,
    required this.onClear,
  });

  final List<AnchorSyncDeliveryEntry> entries;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final latest = entries.first;
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.72),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  latest.status == AnchorSyncDeliveryStatus.delivered
                      ? Icons.cloud_done_outlined
                      : Icons.phone_android,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        latest.titleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: JzSpacing.xxs),
                      Text(
                        '${latest.itemSummaryLabel} via ${latest.endpointLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Clear sync ledger',
                  onPressed: onClear,
                  icon: const Icon(Icons.clear_all),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SyncMetadataPill(
                  icon: Icons.history,
                  label: latest.attemptedAtLabel,
                ),
                SyncMetadataPill(
                  icon: Icons.fact_check_outlined,
                  label: latest.statusLabel,
                ),
                SyncMetadataPill(
                  icon: Icons.inventory_2_outlined,
                  label: latest.itemSummaryLabel,
                ),
                SyncMetadataPill(
                  icon: Icons.vpn_key_outlined,
                  label: latest.shortIdempotencyKey,
                ),
                SyncMetadataPill(
                  icon: Icons.fingerprint,
                  label: latest.payloadFingerprint,
                ),
                SyncMetadataPill(
                  icon: Icons.cloud_queue,
                  label: latest.endpointLabel,
                ),
              ],
            ),
            if (entries.length > 1) ...[
              const SizedBox(height: JzSpacing.sm),
              Text(
                '${entries.length} sync attempts kept on this device',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: JzTypography.label,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
