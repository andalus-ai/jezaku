import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/memory_detail_presentation.dart';
import 'package:jejaku/features/home/widgets/anchor_media_pill.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class MemoryAuditTimelineCard extends StatelessWidget {
  const MemoryAuditTimelineCard({
    required this.memory,
    this.onAcceptRecordingQualityReview,
  });

  final AnchorMemory memory;
  final VoidCallback? onAcceptRecordingQualityReview;

  @override
  Widget build(BuildContext context) {
    final attachment = memory.mediaAttachment;
    final recordingQualityEvent = recordingQualityTimelineEvent(attachment);

    return Card(
      key: const ValueKey('memory_audit_timeline_card'),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.timeline_outlined),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Memory timeline',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: JzSpacing.md),
            MemoryTimelineEventTile(
              icon: Icons.schedule,
              label: 'Capture',
              value: memory.capturedTimelineLabel,
            ),
            if (attachment != null)
              MemoryTimelineEventTile(
                icon: anchorMediaIconFor(attachment.type),
                label: 'Media',
                value: attachment.summaryLabel,
              ),
            if (recordingQualityEvent != null)
              MemoryTimelineEventTile(
                icon: recordingQualityEvent.needsAttention
                    ? Icons.warning_amber_rounded
                    : Icons.fact_check_outlined,
                label: 'Quality review',
                value: recordingQualityEvent.label,
                highlight: recordingQualityEvent.needsAttention,
              ),
            if (recordingQualityEvent?.needsAttention == true &&
                onAcceptRecordingQualityReview != null) ...[
              const SizedBox(height: JzSpacing.xxs),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  key: ValueKey('memory_quality_review_accept_${memory.id}'),
                  onPressed: onAcceptRecordingQualityReview,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Accept quality review'),
                ),
              ),
              const SizedBox(height: 10),
            ],
            MemoryTimelineEventTile(
              icon: memorySyncIcon(memory),
              label: 'Sync',
              value: '${memory.syncStatusLabel} - ${memory.syncReason.label}',
            ),
            MemoryTimelineEventTile(
              icon: memory.moderationStatus == AnchorModerationStatus.approved
                  ? Icons.verified_outlined
                  : Icons.report_outlined,
              label: 'Moderation',
              value: moderationTimelineLabel(memory),
              isLast: true,
            ),
          ],
        ),
      ),
    );
  }
}

class MemoryTimelineEventTile extends StatelessWidget {
  const MemoryTimelineEventTile({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlight;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final iconColor = highlight ? colorScheme.error : colorScheme.primary;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: JzTypography.label,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: highlight
                        ? colorScheme.error
                        : colorScheme.onSurfaceVariant,
                    fontSize: JzTypography.label,
                    fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
