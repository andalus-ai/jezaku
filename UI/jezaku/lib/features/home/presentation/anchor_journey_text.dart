import 'package:intl/intl.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/l10n/l10n.dart';

/// Distances use the same cut-offs as the English labels on the model:
/// metres under 950, one-decimal kilometres under 9.5 km, whole kilometres
/// beyond.
String journeyDistanceText(AppLocalizations l10n, double distanceMeters) {
  if (distanceMeters < 950) {
    return l10n.journeyDistanceMeters(distanceMeters.round());
  }
  final kilometers = distanceMeters / 1000;
  if (kilometers < 9.5) {
    final formatted = NumberFormat.decimalPatternDigits(
      locale: l10n.localeName,
      decimalDigits: 1,
    ).format(kilometers);
    return l10n.journeyDistanceKilometers(formatted);
  }
  return l10n.journeyDistanceKilometers(kilometers.round().toString());
}

extension AnchorJourneyStepText on AnchorJourneyStep {
  /// "250 m left - 4 min left" in the language the app is showing.
  String remainingRouteText(AppLocalizations l10n) {
    if (remainingDistanceMeters <= 0) {
      return l10n.journeyNoDistanceLeft;
    }
    final minutes = remainingWalkMinutes;
    final time = minutes == 0
        ? l10n.journeyTimeLeftUnderMinute
        : l10n.journeyTimeLeftMinutes(minutes);
    return l10n.journeyRouteLeft(
      journeyDistanceText(l10n, remainingDistanceMeters),
      time,
    );
  }
}
