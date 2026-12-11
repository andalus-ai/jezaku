import 'package:jejaku/features/ar_viewer/presentation/ar_troubleshooting_summary.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// Tappable card above the HUD that says what is wrong with the AR session
/// and opens the diagnostics sheet for details.
class ARTroubleshootingBanner extends StatelessWidget {
  const ARTroubleshootingBanner({
    super.key,
    required this.summary,
    required this.onTap,
  });

  final ARTroubleshootingSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent =
        summary.isDeviceLimitation ? colors.secondary : colors.tertiary;
    return Material(
      color: Colors.black.withValues(alpha: 0.78),
      borderRadius: BorderRadius.circular(JzRadius.md),
      child: InkWell(
        key: const ValueKey('ar_troubleshooting_summary'),
        borderRadius: BorderRadius.circular(JzRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(JzSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                summary.isDeviceLimitation
                    ? Icons.info_outline
                    : Icons.build_circle_outlined,
                color: accent,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      summary.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: JzTypography.label,
                      ),
                    ),
                    const SizedBox(height: JzSpacing.xs),
                    Text(
                      summary.message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: JzTypography.caption,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      summary.actionLabel,
                      style: TextStyle(
                        color: accent,
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.35,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: Colors.white70,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
