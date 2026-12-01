import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;

/// The bottom bar of the memory detail screen: open the anchor in AR, or flip
/// the memory between private and public.
class MemoryDetailActionBar extends StatelessWidget {
  const MemoryDetailActionBar({
    super.key,
    required this.isPrivate,
    required this.onViewInAr,
    required this.onTogglePrivacy,
  });

  final bool isPrivate;
  final VoidCallback onViewInAr;
  final VoidCallback onTogglePrivacy;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      minimum: const EdgeInsets.all(JzSpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onViewInAr,
              icon: const Icon(Icons.view_in_ar),
              label: const Text('View in AR'),
            ),
          ),
          const SizedBox(width: JzSpacing.md),
          Expanded(
            child: FilledButton.icon(
              onPressed: onTogglePrivacy,
              icon: Icon(isPrivate ? Icons.public : Icons.lock_outline),
              label: Text(isPrivate ? 'Make Public' : 'Make Private'),
            ),
          ),
        ],
      ),
    );
  }
}
