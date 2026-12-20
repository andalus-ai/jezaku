import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/l10n/app_localizations_en.dart';
import 'package:jejaku/l10n/l10n.dart';

/// [l10n] falls back to English when a caller has not been migrated yet. The
/// messenger sits above the app's localizations, so it cannot supply them.
void showARTrailCompletionSnackBar({
  required ScaffoldMessengerState messenger,
  AppLocalizations? l10n,
  required List<ARTrailAchievementUnlock> unlocks,
  required bool isSaved,
  required VoidCallback? onSave,
}) {
  final text = l10n ?? AppLocalizationsEn();
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(
          unlocks.isEmpty
              ? text.trailSnackCompleted
              : formatARTrailAchievementUnlocks(unlocks),
        ),
        action: isSaved || onSave == null
            ? null
            : SnackBarAction(
                label: text.trailSnackSave,
                onPressed: onSave,
              ),
      ),
    );
}

void showARTrailSavedSnackBar({
  required ScaffoldMessengerState messenger,
  AppLocalizations? l10n,
  required List<ARTrailAchievementUnlock> unlocks,
  required VoidCallback? onReplay,
}) {
  final text = l10n ?? AppLocalizationsEn();
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text.trailSnackSaved),
            if (unlocks.isNotEmpty) ...[
              const SizedBox(height: JzSpacing.xxs),
              Text(formatARTrailAchievementUnlocks(unlocks)),
            ],
          ],
        ),
        action: onReplay == null
            ? null
            : SnackBarAction(
                label: text.trailSnackReplay,
                onPressed: onReplay,
              ),
      ),
    );
}
