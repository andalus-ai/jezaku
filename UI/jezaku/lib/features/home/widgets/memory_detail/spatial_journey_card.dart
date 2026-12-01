import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

class SpatialJourneyCard extends StatelessWidget {
  const SpatialJourneyCard({
    required this.step,
    required this.onOpenMemory,
  });

  final AnchorJourneyStep? step;
  final ValueChanged<AnchorMemory> onOpenMemory;

  @override
  Widget build(BuildContext context) {
    final journeyStep = step;
    if (journeyStep == null || journeyStep.total <= 1) {
      return const SizedBox.shrink();
    }

    return Card(
      key: const ValueKey('spatial_journey_card'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Spatial journey',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.route_outlined, size: 16),
                  label: Text(journeyStep.progressLabel),
                ),
              ],
            ),
            const SizedBox(height: JzSpacing.xs),
            Text(
              '${journeyStep.spatialLabel} from your position',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: JzSpacing.sm),
            JourneyStopTile(
              label: 'Previous',
              emptyLabel: 'This is the first stop',
              memory: journeyStep.previousMemory,
              icon: Icons.chevron_left,
              actionKeyPrefix: 'journey_previous',
              onOpenMemory: onOpenMemory,
            ),
            JourneyStopTile(
              label: 'Next',
              emptyLabel: 'Trail complete',
              memory: journeyStep.nextMemory,
              icon: Icons.chevron_right,
              actionKeyPrefix: 'journey_next',
              onOpenMemory: onOpenMemory,
            ),
          ],
        ),
      ),
    );
  }
}

class JourneyStopTile extends StatelessWidget {
  const JourneyStopTile({
    required this.label,
    required this.emptyLabel,
    required this.memory,
    required this.icon,
    required this.actionKeyPrefix,
    required this.onOpenMemory,
  });

  final String label;
  final String emptyLabel;
  final AnchorMemory? memory;
  final IconData icon;
  final String actionKeyPrefix;
  final ValueChanged<AnchorMemory> onOpenMemory;

  @override
  Widget build(BuildContext context) {
    final journeyMemory = memory;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(journeyMemory?.title ?? emptyLabel),
      trailing: journeyMemory == null
          ? null
          : IconButton(
              key: ValueKey('${actionKeyPrefix}_${journeyMemory.id}'),
              tooltip: 'Open ${journeyMemory.title}',
              icon: const Icon(Icons.arrow_forward),
              onPressed: () => onOpenMemory(journeyMemory),
            ),
      onTap: journeyMemory == null ? null : () => onOpenMemory(journeyMemory),
    );
  }
}
