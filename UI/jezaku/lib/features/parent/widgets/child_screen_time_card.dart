import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';

/// Today's screen time against the daily limit, with a shortcut to review a
/// pending extension request.
class ChildScreenTimeCard extends StatelessWidget {
  const ChildScreenTimeCard({
    super.key,
    required this.child,
    required this.onReviewExtension,
  });

  final ChildAccount child;
  final VoidCallback onReviewExtension;

  @override
  Widget build(BuildContext context) {
    final used = child.todayScreenTime;
    final limit = child.restrictions.dailyLimit;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Screen Time',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: JzTypography.bodyLarge,
                    ),
                  ),
                ),
                Text(screenTimeLabel(used: used, limit: limit)),
              ],
            ),
            const SizedBox(height: JzSpacing.md),
            LinearProgressIndicator(
              semanticsLabel: 'Screen time used today',
              value: screenTimeProgress(used: used, limit: limit),
            ),
            if (child.hasPendingExtension) ...[
              const SizedBox(height: JzSpacing.md),
              FilledButton.icon(
                onPressed: onReviewExtension,
                icon: const Icon(Icons.check),
                label: const Text('Review Extension Request'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
