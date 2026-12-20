import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/l10n/l10n.dart';

/// Trail progress wording in the language the app is showing. The English
/// getters on [ARTrailProgress] stay for diagnostics and older callers.
extension ARTrailProgressText on ARTrailProgress {
  /// "Stop 2 of 4".
  String stopOfText(AppLocalizations l10n) {
    return l10n.trailStopOf(currentStopIndex + 1, totalStops);
  }

  /// "2/4 reached".
  String reachedText(AppLocalizations l10n) {
    return l10n.trailReached(completedStopCount, totalStops);
  }

  /// "2 stops left", or [whenComplete] when none remain.
  String stopsLeftText(AppLocalizations l10n, {required String whenComplete}) {
    final remaining = totalStops - completedStopCount;
    if (remaining <= 0) {
      return whenComplete;
    }
    return l10n.trailStopsLeft(remaining);
  }
}
