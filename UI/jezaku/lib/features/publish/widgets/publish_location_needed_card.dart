import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Shown at the top of the publish form when the capture only has the built-in
/// sample coordinates, so the person knows why "Publish" is unavailable and
/// what to do about it.
class PublishLocationNeededCard extends StatelessWidget {
  const PublishLocationNeededCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Card(
        key: const ValueKey('publish_location_needed_card'),
        color: scheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(JzSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_off, color: scheme.onErrorContainer),
              const SizedBox(width: JzSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.publishNeedsLocationTitle,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: scheme.onErrorContainer,
                          ),
                    ),
                    const SizedBox(height: JzSpacing.xs),
                    Text(
                      l10n.publishNeedsLocationBody,
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
