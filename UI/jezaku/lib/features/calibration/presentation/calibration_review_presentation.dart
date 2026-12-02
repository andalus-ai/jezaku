import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';

/// Which placement issue the calibration review queue is narrowed to.
enum CalibrationReviewFilter {
  all,
  gps,
  compass,
  tilt;

  String label(int count) {
    return switch (this) {
      all => 'All $count',
      gps => 'GPS $count',
      compass => 'Compass $count',
      tilt => 'Tilt $count',
    };
  }

  String applyLabel(int count) {
    if (count == 0) {
      return switch (this) {
        all => 'No suggestions',
        gps => 'No GPS suggestions',
        compass => 'No compass suggestions',
        tilt => 'No tilt suggestions',
      };
    }
    final suggestionLabel = count == 1 ? 'suggestion' : 'suggestions';
    return switch (this) {
      all => 'Apply $count $suggestionLabel',
      gps => 'Apply $count GPS $suggestionLabel',
      compass => 'Apply $count compass $suggestionLabel',
      tilt => 'Apply $count tilt $suggestionLabel',
    };
  }

  String get emptyTitle {
    return switch (this) {
      all => 'No anchors need calibration',
      gps => 'No GPS issues',
      compass => 'No compass issues',
      tilt => 'No tilt issues',
    };
  }

  String get emptyDescription {
    return switch (this) {
      all =>
        'GPS, compass, and tilt issues will appear here until a manual correction is saved.',
      gps => 'Anchors with high GPS drift will appear here.',
      compass => 'Anchors captured without a compass lock will appear here.',
      tilt => 'Anchors captured with high device tilt will appear here.',
    };
  }

  IconData get icon {
    return switch (this) {
      all => Icons.tune,
      gps => Icons.gps_fixed,
      compass => Icons.navigation,
      tilt => Icons.screen_rotation_alt,
    };
  }

  bool matches(AnchorMemory memory) {
    final metadata = memory.captureMetadata;
    return switch (this) {
      all => true,
      gps => metadata.hasGpsDrift,
      compass => metadata.hasCompassDrift,
      tilt => metadata.hasTiltDrift,
    };
  }
}

/// How many of [memories] show the issue [filter] stands for.
int calibrationIssueCountFor(
  List<AnchorMemory> memories,
  CalibrationReviewFilter filter,
) {
  return memories.where(filter.matches).length;
}

/// Placement issues summed over every anchor in the queue.
int totalCalibrationIssueCount(List<AnchorMemory> memories) {
  return memories.fold<int>(
    0,
    (total, memory) => total + memory.captureMetadata.calibrationIssueCount,
  );
}

/// The issue most anchors in the queue share. GPS wins a tie with compass or
/// tilt, and compass wins a tie with tilt.
String mostCommonCalibrationIssueLabel(List<AnchorMemory> memories) {
  final gpsCount = calibrationIssueCountFor(memories, CalibrationReviewFilter.gps);
  final compassCount =
      calibrationIssueCountFor(memories, CalibrationReviewFilter.compass);
  final tiltCount =
      calibrationIssueCountFor(memories, CalibrationReviewFilter.tilt);
  if (gpsCount >= compassCount && gpsCount >= tiltCount) {
    return 'GPS drift high';
  }
  if (compassCount >= tiltCount) {
    return 'Compass unavailable';
  }
  return 'High tilt';
}

/// "1 anchor waiting" / "3 anchors waiting".
String anchorsWaitingLabel(int count) =>
    '$count anchor${count == 1 ? '' : 's'} waiting';

/// "1 total placement issue" / "4 total placement issues".
String totalPlacementIssuesLabel(int count) =>
    '$count total placement issue${count == 1 ? '' : 's'}';

/// Snackbar text after suggested corrections were applied to [count] anchors.
String suggestionsAppliedMessage(int count) {
  final correctionLabel = count == 1 ? 'correction' : 'corrections';
  return 'Applied $count suggested $correctionLabel.';
}

/// Snackbar text after applying suggestions to [count] anchors was undone.
String calibrationsRestoredMessage(int count) {
  final anchorLabel = count == 1 ? 'anchor' : 'anchors';
  return 'Restored $count calibration $anchorLabel.';
}
