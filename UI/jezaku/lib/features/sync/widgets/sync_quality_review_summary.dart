import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class SyncQualityReviewSummary extends StatelessWidget {
  const SyncQualityReviewSummary({
    super.key,
    required this.qualityCount,
    required this.pendingQualityReviewCount,
  });

  final int qualityCount;
  final int pendingQualityReviewCount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final acceptedCount = qualityCount - pendingQualityReviewCount;
    final hasPendingReview = pendingQualityReviewCount > 0;

    return DecoratedBox(
      key: const ValueKey('sync_quality_review_summary'),
      decoration: BoxDecoration(
        color: hasPendingReview
            ? colorScheme.errorContainer.withValues(alpha: 0.62)
            : colorScheme.primaryContainer.withValues(alpha: 0.56),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: (hasPendingReview ? colorScheme.error : colorScheme.primary)
              .withValues(alpha: 0.18),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Row(
          children: [
            Icon(
              hasPendingReview
                  ? Icons.warning_amber_rounded
                  : Icons.fact_check_outlined,
              color: hasPendingReview
                  ? colorScheme.onErrorContainer
                  : colorScheme.onPrimaryContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasPendingReview
                        ? 'Quality reviews pending'
                        : 'Quality reviews ready for sync',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasPendingReview
                          ? colorScheme.onErrorContainer
                          : colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: JzSpacing.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SyncQualityCountChip(
                        key: const ValueKey('sync_quality_pending_count'),
                        icon: Icons.pending_actions,
                        label: _pendingReviewLabel,
                      ),
                      SyncQualityCountChip(
                        key: const ValueKey('sync_quality_accepted_count'),
                        icon: Icons.fact_check_outlined,
                        label: _acceptedReviewLabel(acceptedCount),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _pendingReviewLabel {
    final reviewLabel = pendingQualityReviewCount == 1 ? 'review' : 'reviews';
    return '$pendingQualityReviewCount pending $reviewLabel';
  }

  String _acceptedReviewLabel(int acceptedCount) {
    return '$acceptedCount accepted';
  }
}

class SyncQualityCountChip extends StatelessWidget {
  const SyncQualityCountChip({
    super.key,
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(JzRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: colorScheme.primary, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: JzTypography.label,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
