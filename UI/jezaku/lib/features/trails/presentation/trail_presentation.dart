import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:material_ui/material_ui.dart' show IconData, Icons;

/// The icon that stands for where a trail was started from.
IconData trailSourceIcon(ARTrailSource source) {
  return switch (source) {
    ARTrailSource.nearby => Icons.near_me_outlined,
    ARTrailSource.camera => Icons.photo_camera_outlined,
    ARTrailSource.discover => Icons.explore_outlined,
    ARTrailSource.gallery => Icons.photo_library_outlined,
    ARTrailSource.search => Icons.search,
    ARTrailSource.virtualWall => Icons.view_in_ar_outlined,
    ARTrailSource.memoryDetails => Icons.place_outlined,
    ARTrailSource.custom => Icons.route_outlined,
  };
}

/// The route to open to start another trail from the same place.
String routeForTrailSource(ARTrailSource source) {
  return switch (source) {
    ARTrailSource.nearby => AppRoutes.root,
    ARTrailSource.camera => AppRoutes.camera,
    ARTrailSource.discover => AppRoutes.memorySearch,
    ARTrailSource.gallery => AppRoutes.gallery,
    ARTrailSource.search => AppRoutes.memorySearch,
    ARTrailSource.virtualWall => AppRoutes.virtualWalls,
    ARTrailSource.memoryDetails => AppRoutes.memorySearch,
    ARTrailSource.custom => AppRoutes.arViewer,
  };
}

/// The locked achievement closest to being unlocked, or null when every one
/// is unlocked. On equal progress the earlier achievement wins.
ARTrailAchievement? nextTrailAchievement(
  List<ARTrailAchievement> achievements,
) {
  ARTrailAchievement? nextAchievement;
  for (final achievement in achievements) {
    if (achievement.isUnlocked) {
      continue;
    }
    if (nextAchievement == null ||
        achievement.progressRatio > nextAchievement.progressRatio) {
      nextAchievement = achievement;
    }
  }
  return nextAchievement;
}

/// "2 stops left" for a trail in progress; [whenComplete] when none remain.
/// Each surface words the finished state differently, so the caller says how.
String remainingStopCountLabel(
  ARTrailProgress progress, {
  required String whenComplete,
}) {
  final remainingStopCount = progress.totalStops - progress.completedStopCount;
  if (remainingStopCount <= 0) {
    return whenComplete;
  }
  final stopLabel = remainingStopCount == 1 ? 'stop' : 'stops';
  return '$remainingStopCount $stopLabel left';
}
