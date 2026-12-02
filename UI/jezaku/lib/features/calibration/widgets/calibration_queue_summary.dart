import 'package:jejaku/features/calibration/presentation/calibration_review_presentation.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class CalibrationQueueSummary extends StatelessWidget {
  const CalibrationQueueSummary({
    required this.memories,
    required this.actionMemories,
    required this.selectedFilter,
    required this.onApplyAllSuggestions,
  });

  final List<AnchorMemory> memories;
  final List<AnchorMemory> actionMemories;
  final CalibrationReviewFilter selectedFilter;
  final VoidCallback onApplyAllSuggestions;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final topMemory = memories.first;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(JzRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.priority_high,
                  color: colorScheme.onPrimaryContainer,
                  size: 18,
                ),
                const SizedBox(width: JzSpacing.sm),
                Expanded(
                  child: Text(
                    'Review priority',
                    style: TextStyle(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                CalibrationSummaryChip(
                  icon: Icons.tune,
                  label: anchorsWaitingLabel(memories.length),
                ),
                CalibrationSummaryChip(
                  icon: Icons.warning_amber,
                  label: totalPlacementIssuesLabel(
                    totalCalibrationIssueCount(memories),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Most common: ${mostCommonCalibrationIssueLabel(memories)}',
              style: TextStyle(color: colorScheme.onPrimaryContainer),
            ),
            const SizedBox(height: JzSpacing.xs),
            Text(
              'Highest priority: ${topMemory.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colorScheme.onPrimaryContainer),
            ),
            const SizedBox(height: JzSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey(
                  'calibration_review_apply_all_suggestions',
                ),
                onPressed:
                    actionMemories.isEmpty ? null : onApplyAllSuggestions,
                icon: const Icon(Icons.auto_fix_high),
                label: Text(selectedFilter.applyLabel(actionMemories.length)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CalibrationSummaryChip extends StatelessWidget {
  const CalibrationSummaryChip({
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
