import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/trail_progress_text.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class ContinueARTrailCard extends StatelessWidget {
  const ContinueARTrailCard({
    super.key,
    required this.progress,
    required this.currentStopTitle,
    required this.onResume,
  });

  final ARTrailProgress progress;
  final String? currentStopTitle;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final currentTitle = currentStopTitle?.trim();

    return DecoratedBox(
      key: const ValueKey('home_continue_ar_trail_card'),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer.withValues(alpha: 0.54),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(
          color: colorScheme.secondary.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: colorScheme.secondary,
              foregroundColor: colorScheme.onSecondary,
              child: const Icon(Icons.route_outlined, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.homeContinueTrailTitle,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: JzSpacing.xxs),
                  Text(
                    progress.session.title,
                    key: const ValueKey('home_continue_ar_trail_title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onSecondaryContainer,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: JzSpacing.xxs),
                  Text(
                    [
                      '${progress.stopOfText(l10n)} - ${progress.reachedText(l10n)}',
                      if (currentTitle != null && currentTitle.isNotEmpty)
                        currentTitle,
                      progress.stopsLeftText(
                        l10n,
                        whenComplete: l10n.trailReadyToFinish,
                      ),
                    ].join(' - '),
                    key: const ValueKey('home_continue_ar_trail_progress'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onSecondaryContainer
                          .withValues(alpha: 0.78),
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: JzSpacing.sm),
            FilledButton.tonalIcon(
              key: const ValueKey('home_continue_ar_trail_resume_button'),
              onPressed: onResume,
              icon: const Icon(Icons.play_arrow, size: 18),
              label: Text(l10n.homeContinueTrailResume),
            ),
          ],
        ),
      ),
    );
  }
}
