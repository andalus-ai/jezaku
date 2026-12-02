import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/widgets/child_metric_tile.dart';

/// Photos, places and comments from the child's past week.
class ChildWeeklyStatsCard extends StatelessWidget {
  const ChildWeeklyStatsCard({super.key, required this.child});

  final ChildAccount child;

  @override
  Widget build(BuildContext context) {
    final stats = child.weeklyStats;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Weekly Activity',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: JzTypography.bodyLarge,
              ),
            ),
            const SizedBox(height: JzSpacing.md),
            Row(
              children: [
                Expanded(
                  child: ChildMetricTile(
                    label: 'Photos',
                    value: '${stats.photosCaptured}',
                  ),
                ),
                Expanded(
                  child: ChildMetricTile(
                    label: 'Places',
                    value: '${stats.locationsVisited}',
                  ),
                ),
                Expanded(
                  child: ChildMetricTile(
                    label: 'Comments',
                    value: '${stats.commentsPosted}',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
