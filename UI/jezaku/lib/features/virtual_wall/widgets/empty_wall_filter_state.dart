import 'package:jejaku/features/virtual_wall/states/wall_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;

class EmptyWallFilterState extends StatelessWidget {
  const EmptyWallFilterState({
    required this.filter,
    required this.query,
    super.key,
  });

  final ARWallFilter filter;
  final String query;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.grid_view, color: colorScheme.primary, size: 56),
            const SizedBox(height: JzSpacing.md),
            Text(
              query.isEmpty
                  ? 'No ${filter.label.toLowerCase()} walls'
                  : 'No matching walls',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Create or join a wall to see it in this view.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
