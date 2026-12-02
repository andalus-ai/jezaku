import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzThemeTokens;
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';
import 'package:jejaku/features/parent/widgets/child_metric_tile.dart';

/// One child on the parent's list: avatar, presence, a pending-request chip and
/// today's screen time, blocked content and zone count. Tapping opens the
/// child's safety dashboard.
class ChildSummaryCard extends StatelessWidget {
  const ChildSummaryCard({
    super.key,
    required this.child,
    required this.onTap,
  });

  final ChildAccount child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(JzRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(JzSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: colorScheme.primaryContainer,
                    child: Text(
                      childInitial(child.name),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: JzSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          child.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          childPresenceLabel(child),
                          style: TextStyle(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (child.hasPendingExtension)
                    Chip(
                      label: const Text('Request'),
                      backgroundColor: JzThemeTokens.of(context)
                          .warning
                          .withValues(alpha: 0.18),
                    ),
                ],
              ),
              const SizedBox(height: JzSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: ChildMetricTile(
                      label: 'Screen time',
                      value: formatDuration(child.todayScreenTime),
                    ),
                  ),
                  Expanded(
                    child: ChildMetricTile(
                      label: 'Blocked',
                      value: '${child.blockedContentToday}',
                    ),
                  ),
                  Expanded(
                    child: ChildMetricTile(
                      label: 'Zones',
                      value: '${child.safeZones.length}',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
