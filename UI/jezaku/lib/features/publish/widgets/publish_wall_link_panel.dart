import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

class PublishWallLinkPanel extends StatelessWidget {
  const PublishWallLinkPanel({
    required this.walls,
    required this.selectedWallIds,
    required this.onToggleWall,
  });

  final List<ARWall> walls;
  final Set<String> selectedWallIds;
  final void Function(String wallId, bool selected) onToggleWall;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selectedCount = selectedWallIds.length;

    return Card(
      key: const ValueKey('publish_wall_link_panel'),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Virtual Wall',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.grid_view, size: 16),
                  label: Text('$selectedCount selected'),
                ),
              ],
            ),
            const SizedBox(height: JzSpacing.xs),
            Text(
              'Link this memory to collaborative wall context.',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: JzSpacing.md),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final wall in walls)
                  FilterChip(
                    key: ValueKey('publish_wall_${wall.id}'),
                    avatar: Icon(
                      wall.isPublic ? Icons.public : Icons.group,
                      size: 18,
                    ),
                    label: Text(wall.title),
                    selected: selectedWallIds.contains(wall.id),
                    onSelected: (selected) => onToggleWall(wall.id, selected),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
