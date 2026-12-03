import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:jejaku/features/parent/models/child_account.dart';

/// The child's last known location under a map placeholder.
class ChildLocationCard extends StatelessWidget {
  const ChildLocationCard({super.key, required this.child});

  final ChildAccount child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Live Location',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: JzTypography.bodyLarge,
              ),
            ),
            const SizedBox(height: JzSpacing.md),
            AspectRatio(
              aspectRatio: 2.2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(JzRadius.md),
                ),
                child: const Center(child: Icon(Icons.map_outlined, size: 56)),
              ),
            ),
            const SizedBox(height: JzSpacing.md),
            Text(child.lastKnownLocation),
          ],
        ),
      ),
    );
  }
}
