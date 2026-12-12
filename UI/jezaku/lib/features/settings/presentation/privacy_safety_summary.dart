import 'package:jejaku/features/settings/models/app_settings.dart';
import 'package:jejaku/l10n/l10n.dart';

/// "1 blocked account" / "2 blocked accounts" in the device language.
String blockedAccountsText(AppLocalizations l10n, AppSettings settings) =>
    l10n.settingsBlockedAccounts(settings.blockedAccounts.length);

/// The one-line summary under "Privacy and safety" on the settings screen:
/// location precision, comment default and the number of blocked accounts.
String privacySafetySummaryText(AppLocalizations l10n, AppSettings settings) {
  final location = settings.sharePreciseLocation
      ? l10n.settingsPreciseLocationOn
      : l10n.settingsApproximateLocationOnly;
  final comments = settings.commentsEnabledByDefault
      ? l10n.settingsCommentsOn
      : l10n.settingsCommentsOff;
  return '$location - $comments - ${blockedAccountsText(l10n, settings)}';
}
