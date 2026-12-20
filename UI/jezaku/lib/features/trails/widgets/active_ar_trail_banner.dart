import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/trail_progress_text.dart';
import 'package:jejaku/l10n/l10n.dart';

class ActiveARTrailBanner extends StatelessWidget {
  const ActiveARTrailBanner({
    super.key,
    required this.progress,
    required this.onResume,
    required this.onDismiss,
    this.currentStopTitle,
    this.nextStopTitle,
    this.nextLegLabel,
    this.remainingEffortLabel,
    this.missingStopLabel,
    this.onOpenMissingStop,
    this.onOpenRoute,
    this.onFinish,
  });

  final ARTrailProgress progress;
  final VoidCallback onResume;
  final VoidCallback onDismiss;
  final String? currentStopTitle;
  final String? nextStopTitle;
  final String? nextLegLabel;
  final String? remainingEffortLabel;
  final String? missingStopLabel;
  final VoidCallback? onOpenMissingStop;
  final VoidCallback? onOpenRoute;
  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final stopContextLabel = _stopContextLabel(
      l10n: l10n,
      progress: progress,
      currentStopTitle: currentStopTitle,
      nextStopTitle: nextStopTitle,
      nextLegLabel: nextLegLabel,
    );

    return Material(
      key: const ValueKey('active_ar_trail_banner'),
      elevation: 8,
      borderRadius: BorderRadius.circular(JzRadius.sm),
      color: colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              child: const Icon(Icons.route_outlined, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    progress.session.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: JzSpacing.xxs),
                  Text(
                    '${progress.stopOfText(l10n)} - ${progress.reachedText(l10n)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: JzTypography.label,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_hasText(remainingEffortLabel)) ...[
                    const SizedBox(height: JzSpacing.xxs),
                    Text(
                      remainingEffortLabel!.trim(),
                      key: const ValueKey('active_ar_trail_remaining_effort'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: JzTypography.label,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                  if (_hasText(missingStopLabel)) ...[
                    const SizedBox(height: JzSpacing.xxs),
                    Text(
                      missingStopLabel!.trim(),
                      key: const ValueKey('active_ar_trail_missing_stop'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorScheme.tertiary,
                        fontSize: JzTypography.label,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                  if (stopContextLabel != null) ...[
                    const SizedBox(height: JzSpacing.xxs),
                    Text(
                      stopContextLabel,
                      key: const ValueKey('active_ar_trail_stop_context'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorScheme.primary,
                        fontSize: JzTypography.label,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: JzSpacing.sm),
            if (_hasText(missingStopLabel) && onOpenMissingStop != null)
              IconButton(
                key: const ValueKey('active_ar_trail_missing_stop_button'),
                tooltip: l10n.trailBannerGoToMissing,
                onPressed: onOpenMissingStop,
                icon: const Icon(Icons.near_me_outlined),
                color: colorScheme.tertiary,
              ),
            if (onOpenRoute != null)
              IconButton(
                key: const ValueKey('active_ar_trail_route_button'),
                tooltip: l10n.trailBannerRoute,
                onPressed: onOpenRoute,
                icon: const Icon(Icons.alt_route),
                color: colorScheme.primary,
              ),
            if (onFinish != null)
              IconButton(
                key: const ValueKey('active_ar_trail_finish_button'),
                tooltip: l10n.trailBannerFinish,
                onPressed: onFinish,
                icon: const Icon(Icons.check_circle_outline),
                color: colorScheme.primary,
              ),
            IconButton(
              key: const ValueKey('active_ar_trail_resume_button'),
              tooltip: l10n.trailBannerResume,
              onPressed: onResume,
              icon: const Icon(Icons.play_arrow),
              color: colorScheme.primary,
            ),
            IconButton(
              key: const ValueKey('active_ar_trail_dismiss_button'),
              tooltip: l10n.trailBannerDismiss,
              onPressed: onDismiss,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}

bool _hasText(String? value) {
  return value != null && value.trim().isNotEmpty;
}

String? _stopContextLabel({
  required AppLocalizations l10n,
  required ARTrailProgress progress,
  required String? currentStopTitle,
  required String? nextStopTitle,
  required String? nextLegLabel,
}) {
  final currentTitle = currentStopTitle?.trim();
  if (currentTitle == null || currentTitle.isEmpty) {
    return null;
  }

  final nextTitle = nextStopTitle?.trim();
  if (progress.currentStopIndex >= progress.totalStops - 1) {
    final status = progress.completedStopCount < progress.totalStops
        ? progress.stopsLeftText(l10n, whenComplete: l10n.trailReadyToFinish)
        : l10n.trailReadyToFinish;
    return l10n.trailBannerAtStatus(currentTitle, status);
  }
  if (nextTitle == null || nextTitle.isEmpty) {
    return l10n.trailBannerAt(currentTitle);
  }

  final legLabel = nextLegLabel?.trim();
  if (legLabel == null || legLabel.isEmpty) {
    return l10n.trailBannerAtNext(currentTitle, nextTitle);
  }
  return l10n.trailBannerAtNextLeg(currentTitle, nextTitle, legLabel);
}
