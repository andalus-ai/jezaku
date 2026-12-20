import 'package:jejaku/features/home/services/viewer_location.dart';
import 'package:jejaku/l10n/l10n.dart' show AppLocalizations;

enum ViewerLocationStatusLevel { good, fair, poor, unavailable }

/// Human-facing summary of how trustworthy the viewer position is.
///
/// [label] is the English text (logs, tests); screens show [labelFor], which
/// follows the app language.
class ViewerLocationStatus {
  const ViewerLocationStatus({
    required this.label,
    required this.level,
    this.accuracyMeters,
  });

  final String label;
  final ViewerLocationStatusLevel level;

  /// Whole metres of GPS accuracy, when the fix reports a usable one.
  final int? accuracyMeters;

  /// The label in the app's language.
  String labelFor(AppLocalizations l10n) {
    final meters = accuracyMeters;
    if (meters != null) {
      return l10n.homeGpsAccuracy(meters);
    }
    return level == ViewerLocationStatusLevel.unavailable
        ? l10n.homeLocationUnavailable
        : l10n.homeGpsActive;
  }
}

const goodGpsAccuracyMeters = 10.0;
const fairGpsAccuracyMeters = 30.0;

ViewerLocationStatus describeViewerLocation(ViewerLocation location) {
  if (!location.isLive) {
    return const ViewerLocationStatus(
      label: 'Location unavailable',
      level: ViewerLocationStatusLevel.unavailable,
    );
  }
  final accuracy = location.accuracyMeters;
  if (accuracy == null || !accuracy.isFinite || accuracy < 0) {
    return const ViewerLocationStatus(
      label: 'GPS active',
      level: ViewerLocationStatusLevel.fair,
    );
  }
  final meters = accuracy.round();
  final label = 'GPS ±$meters m';
  final level = accuracy <= goodGpsAccuracyMeters
      ? ViewerLocationStatusLevel.good
      : accuracy <= fairGpsAccuracyMeters
          ? ViewerLocationStatusLevel.fair
          : ViewerLocationStatusLevel.poor;
  return ViewerLocationStatus(
    label: label,
    level: level,
    accuracyMeters: meters,
  );
}
