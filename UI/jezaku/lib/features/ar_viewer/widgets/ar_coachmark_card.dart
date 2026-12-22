import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// A short, dismissible "how AR works" card for people opening the AR viewer
/// for the first time. It can be brought back from the HUD settings sheet.
class ARCoachmarkCard extends StatelessWidget {
  const ARCoachmarkCard({required this.onDismiss, super.key});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tips = <(IconData, String)>[
      (Icons.screen_rotation_alt_outlined, l10n.arCoachTipScan),
      (Icons.touch_app_outlined, l10n.arCoachTipFocus),
      (Icons.place_outlined, l10n.arCoachTipOnSite),
    ];

    // One block for a screen reader: the title, then the tips, then the
    // button. Icons are excluded below.
    return Semantics(
      container: true,
      child: DecoratedBox(
        key: const ValueKey('ar_coachmark_card'),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(JzRadius.md),
          border: Border.all(color: Colors.white24),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.arCoachTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: JzTypography.label,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: JzSpacing.sm),
              for (final (icon, text) in tips)
                Padding(
                  padding: const EdgeInsets.only(bottom: JzSpacing.xs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Icon(icon, color: Colors.white70, size: 18),
                      ),
                      const SizedBox(width: JzSpacing.sm),
                      Expanded(
                        child: Text(
                          text,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: JzTypography.caption,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const ValueKey('ar_coachmark_dismiss_button'),
                  onPressed: onDismiss,
                  child: Text(l10n.arCoachGotIt),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
