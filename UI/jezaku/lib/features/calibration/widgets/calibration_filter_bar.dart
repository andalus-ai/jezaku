import 'package:jejaku/features/calibration/presentation/calibration_review_presentation.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;
import 'package:material_ui/material_ui.dart';

class CalibrationFilterBar extends StatelessWidget {
  const CalibrationFilterBar({
    required this.memories,
    required this.selectedFilter,
    required this.onSelected,
  });

  final List<AnchorMemory> memories;
  final CalibrationReviewFilter selectedFilter;
  final ValueChanged<CalibrationReviewFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(JzRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Review by issue',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final filter in CalibrationReviewFilter.values)
                  FilterChip(
                    avatar: Icon(filter.icon, size: 16),
                    label: Text(filter.label(calibrationIssueCountFor(memories, filter))),
                    selected: selectedFilter == filter,
                    onSelected: (_) => onSelected(filter),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
