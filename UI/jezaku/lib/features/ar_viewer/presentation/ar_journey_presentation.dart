import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';

/// Where the viewer stands in a journey, deciding which cues the journey
/// panel shows.
///
/// A journey is either a plain walk through nearby frames or a *source trail*
/// (it has a [title]) that must be completed: at the last stop the trail is
/// only complete once every stop was actually reached.
class ARJourneyStatus {
  const ARJourneyStatus({
    required this.isSourceTrail,
    required this.isTrailComplete,
    required this.hasUnreachedStopsAtEnd,
    required this.unreachedStopCount,
  });

  factory ARJourneyStatus.of({
    required AnchorJourneyStep step,
    required String? title,
    required ARTrailProgress? progress,
  }) {
    final isSourceTrail = title != null;
    final isAtRouteEnd = isSourceTrail && step.nextMemory == null;
    final hasReachedAll = hasReachedAllTrailStops(progress, step.total);
    return ARJourneyStatus(
      isSourceTrail: isSourceTrail,
      isTrailComplete: isAtRouteEnd && hasReachedAll,
      hasUnreachedStopsAtEnd: isAtRouteEnd && !hasReachedAll,
      unreachedStopCount: unreachedTrailStopCount(progress, step.total),
    );
  }

  final bool isSourceTrail;
  final bool isTrailComplete;
  final bool hasUnreachedStopsAtEnd;
  final int unreachedStopCount;

  /// A source trail with stops still ahead: the next leg and the direction cue
  /// are relevant.
  bool get isRouteInProgress =>
      isSourceTrail && !isTrailComplete && !hasUnreachedStopsAtEnd;

  /// First line: the trail's title, or the plain journey's progress.
  String headline(AnchorJourneyStep step, String? title) {
    return title ?? 'Journey ${step.progressLabel}';
  }

  /// Second line: progress plus how far the next stop is, the trail's
  /// completion, or how many stops were skipped.
  String subtitle(AnchorJourneyStep step) {
    if (!isSourceTrail) {
      return '${step.spatialLabel} from your position';
    }
    if (isTrailComplete) {
      return '${step.progressLabel} - Trail complete';
    }
    if (hasUnreachedStopsAtEnd) {
      return '${step.progressLabel} - '
          '${unreachedStopsLabel(unreachedStopCount)}';
    }
    return '${step.progressLabel} - ${step.spatialLabel} from your position';
  }
}

/// How many of the trail's stops the wall covers, e.g. `2/5 stops + 1 wall`;
/// `null` when the wall covers none or the trail is empty.
String? wallCoverageLabel({
  required int? stopCount,
  required int totalStops,
  required int extraWallCount,
}) {
  final resolvedStopCount = stopCount;
  if (resolvedStopCount == null || resolvedStopCount <= 0 || totalStops <= 0) {
    return null;
  }

  final stopLabel = resolvedStopCount == 1 ? 'stop' : 'stops';
  final coverageLabel = '$resolvedStopCount/$totalStops $stopLabel';
  if (extraWallCount <= 0) {
    return coverageLabel;
  }

  final wallLabel = extraWallCount == 1 ? 'wall' : 'walls';
  return '$coverageLabel + $extraWallCount $wallLabel';
}

/// Without progress (a plain journey) every stop counts as reached.
bool hasReachedAllTrailStops(ARTrailProgress? progress, int totalStops) {
  return progress == null || progress.completedStopCount >= totalStops;
}

int unreachedTrailStopCount(ARTrailProgress? progress, int totalStops) {
  if (progress == null) {
    return 0;
  }
  final remainingStopCount = totalStops - progress.completedStopCount;
  return remainingStopCount < 0 ? 0 : remainingStopCount;
}

String unreachedStopsLabel(int count) {
  final stopLabel = count == 1 ? 'stop' : 'stops';
  return '$count $stopLabel left';
}

/// `Next missing <title> - <where>`; `null` when no stop is missing.
String? nextMissingStopLabel(AnchorMemory? missingStop, String? spatialLabel) {
  if (missingStop == null) {
    return null;
  }
  final trimmedSpatialLabel = spatialLabel?.trim();
  if (trimmedSpatialLabel == null || trimmedSpatialLabel.isEmpty) {
    return 'Next missing ${missingStop.title}';
  }
  return 'Next missing ${missingStop.title} - $trimmedSpatialLabel';
}

/// State of one stop on the trail timeline.
enum TrailTimelineStatus {
  completed,
  current,
  missing,
  upcoming;

  String get key {
    return switch (this) {
      TrailTimelineStatus.completed => 'completed',
      TrailTimelineStatus.current => 'current',
      TrailTimelineStatus.missing => 'missing',
      TrailTimelineStatus.upcoming => 'upcoming',
    };
  }

  String stopLabel(int stopNumber) {
    return switch (this) {
      TrailTimelineStatus.completed => 'Stop $stopNumber completed',
      TrailTimelineStatus.current => 'Stop $stopNumber current',
      TrailTimelineStatus.missing => 'Stop $stopNumber missing before finish',
      TrailTimelineStatus.upcoming => 'Stop $stopNumber upcoming',
    };
  }

  /// Completed and current stops are "reached" for the connector between them.
  bool get isReached => this == completed || this == current;
}

/// The status of every stop of [step]'s journey.
///
/// With trail [progress], a stop is completed when the session recorded it,
/// and one *behind* the current stop that was not recorded is missing. Without
/// progress, everything behind the current stop counts as completed.
List<TrailTimelineStatus> trailTimelineStatuses(
  AnchorJourneyStep step,
  ARTrailProgress? progress,
) {
  return [
    for (var index = 0; index < step.total; index++)
      _statusFor(index, step.index, progress),
  ];
}

/// Whether the connector after stop [index] is drawn as completed.
bool isTrailConnectorCompleted(List<TrailTimelineStatus> statuses, int index) {
  return statuses[index].isReached && statuses[index + 1].isReached;
}

TrailTimelineStatus _statusFor(
  int index,
  int currentIndex,
  ARTrailProgress? progress,
) {
  if (index == currentIndex) {
    return TrailTimelineStatus.current;
  }
  if (progress != null && index < progress.session.memoryIds.length) {
    final memoryId = progress.session.memoryIds[index];
    if (progress.completedMemoryIds.contains(memoryId)) {
      return TrailTimelineStatus.completed;
    }
    if (index < currentIndex) {
      return TrailTimelineStatus.missing;
    }
    return TrailTimelineStatus.upcoming;
  }
  if (index < currentIndex) {
    return TrailTimelineStatus.completed;
  }
  return TrailTimelineStatus.upcoming;
}
