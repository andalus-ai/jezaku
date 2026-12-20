import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart';
import 'package:jejaku/l10n/l10n.dart';

/// Empty state shared by the home list and the gallery.
///
/// With no memories at all it invites the first capture. When memories exist
/// but the current filter hides them, it offers a way back instead.
class MemoryEmptyState extends StatelessWidget {
  const MemoryEmptyState({
    required this.hasAnyMemories,
    required this.onCapture,
    required this.onResetFilter,
    super.key,
  });

  final bool hasAnyMemories;
  final VoidCallback onCapture;
  final VoidCallback onResetFilter;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final title =
        hasAnyMemories ? l10n.homeEmptyNoMatchTitle : l10n.homeEmptyNoneTitle;
    final message = hasAnyMemories
        ? l10n.homeEmptyNoMatchMessage
        : l10n.homeEmptyNoneMessage;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(JzSpacing.xl),
        child: Semantics(
          container: true,
          label: '$title. $message',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(
                  hasAnyMemories
                      ? Icons.filter_alt_off_outlined
                      : Icons.add_location_alt_outlined,
                  color: colorScheme.outline,
                  size: 48,
                ),
              ),
              const SizedBox(height: JzSpacing.md),
              Text(title, style: textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: JzSpacing.lg),
              if (hasAnyMemories)
                JzButton(
                  label: l10n.homeEmptyShowAll,
                  variant: JzButtonVariant.outline,
                  leading: const Icon(Icons.clear_all),
                  onPressed: onResetFilter,
                )
              else
                JzButton(
                  label: l10n.homeEmptyCapture,
                  leading: const Icon(Icons.photo_camera_outlined),
                  onPressed: onCapture,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
