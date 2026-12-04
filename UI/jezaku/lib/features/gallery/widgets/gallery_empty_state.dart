import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/features/gallery/presentation/gallery_presentation.dart';

/// Shown when the selected gallery view keeps no memories.
class GalleryEmptyState extends StatelessWidget {
  const GalleryEmptyState({
    super.key,
    required this.view,
    required this.onShowAll,
  });

  final GalleryView view;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = view.label.toLowerCase();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.photo_library_outlined,
              color: colorScheme.outline,
              size: 56,
            ),
            const SizedBox(height: JzSpacing.md),
            Text(
              'No $label memories',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Try another gallery filter or return to all memories.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: JzSpacing.md),
            FilledButton.icon(
              onPressed: onShowAll,
              icon: const Icon(Icons.clear_all),
              label: const Text('Show all'),
            ),
          ],
        ),
      ),
    );
  }
}
