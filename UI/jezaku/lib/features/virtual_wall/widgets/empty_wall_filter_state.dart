import 'package:jejaku/features/virtual_wall/states/wall_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzEmptyState;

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
    return JzEmptyState(
      icon: const Icon(Icons.grid_view),
      title: query.isEmpty
          ? 'No ${filter.label.toLowerCase()} walls'
          : 'No matching walls',
      description: 'Create or join a wall to see it in this view.',
    );
  }
}
