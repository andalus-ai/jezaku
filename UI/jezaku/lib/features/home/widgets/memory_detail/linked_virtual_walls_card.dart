import 'package:jejaku/features/home/presentation/memory_detail_presentation.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

class LinkedVirtualWallsCard extends StatelessWidget {
  const LinkedVirtualWallsCard({
    required this.walls,
    required this.onOpenWall,
    required this.onStartWallTrail,
  });

  final List<ARWall> walls;
  final ValueChanged<ARWall> onOpenWall;
  final ValueChanged<ARWall> onStartWallTrail;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      key: const ValueKey('memory_linked_walls_card'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Virtual walls',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.grid_view, size: 16),
                  label: Text(linkedWallCountLabel(walls.length)),
                ),
              ],
            ),
            const SizedBox(height: JzSpacing.xs),
            Text(
              'Collaborative walls using this anchor',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: JzSpacing.sm),
            for (final wall in walls)
              ListTile(
                key: ValueKey('memory_wall_${wall.id}'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(wall.isPublic ? Icons.public : Icons.group),
                title: Text(wall.title),
                subtitle: Text(
                  '${wall.distanceLabel} - ${wall.memberCountLabel} - '
                  '${wall.itemCountLabel}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey('memory_wall_trail_${wall.id}'),
                      tooltip: 'Start ${wall.title} trail',
                      icon: const Icon(Icons.route_outlined),
                      onPressed: () => onStartWallTrail(wall),
                    ),
                    IconButton(
                      key: ValueKey('memory_wall_open_${wall.id}'),
                      tooltip: 'Open ${wall.title}',
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: () => onOpenWall(wall),
                    ),
                  ],
                ),
                onTap: () => onOpenWall(wall),
              ),
          ],
        ),
      ),
    );
  }
}
