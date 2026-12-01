import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/presentation/memory_detail_presentation.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

class NearbyAnchorsCard extends StatelessWidget {
  const NearbyAnchorsCard({
    required this.nearbyAnchors,
    required this.onOpenDetails,
    required this.onOpenAr,
  });

  final List<NearbyAnchorContext> nearbyAnchors;
  final ValueChanged<AnchorMemory> onOpenDetails;
  final ValueChanged<AnchorMemory> onOpenAr;

  @override
  Widget build(BuildContext context) {
    if (nearbyAnchors.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nearby anchors',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: JzSpacing.xs),
            Text(
              'Spatial neighbors around this memory',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: JzSpacing.sm),
            for (final nearbyAnchor in nearbyAnchors)
              ListTile(
                key: ValueKey('nearby_anchor_${nearbyAnchor.memory.id}'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  nearbyAnchor.memory.isPrivate
                      ? Icons.lock_outline
                      : Icons.place_outlined,
                ),
                title: Text(nearbyAnchor.memory.title),
                subtitle: Text(
                  '${nearbyAnchor.distanceLabel} ${nearbyAnchor.directionLabel} '
                  '- ${nearbyAnchor.memory.anchorHealthLabel}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey(
                        'nearby_anchor_details_${nearbyAnchor.memory.id}',
                      ),
                      tooltip: 'Open ${nearbyAnchor.memory.title} details',
                      icon: const Icon(Icons.info_outline),
                      onPressed: () => onOpenDetails(nearbyAnchor.memory),
                    ),
                    if (nearbyAnchor.memory.hasArExperience)
                      IconButton(
                        key: ValueKey(
                          'nearby_anchor_ar_${nearbyAnchor.memory.id}',
                        ),
                        tooltip: 'View ${nearbyAnchor.memory.title} in AR',
                        icon: const Icon(Icons.view_in_ar),
                        onPressed: () => onOpenAr(nearbyAnchor.memory),
                      ),
                  ],
                ),
                onTap: () => onOpenDetails(nearbyAnchor.memory),
              ),
          ],
        ),
      ),
    );
  }
}
