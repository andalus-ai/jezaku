import 'package:jejaku/features/ar_viewer/services/viewer_geo.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

/// Wording of the opt-in AR debug log lines.
///
/// Kept apart from the screen so the format, which people read when they
/// diagnose a lagging or mis-placed viewer, is stable and tested. The screen
/// decides when to log; this decides what a line says.
abstract final class ARDebugMessages {
  /// `[a,b,c]`, with no spaces so lines stay short.
  static String ids(Iterable<String> ids) => '[${ids.join(',')}]';

  static String sessionCreated({
    required int generation,
    required DateTime sessionStartedAt,
  }) {
    return 'native view created generation=$generation '
        'sessionStartedAt=${sessionStartedAt.toIso8601String()} '
        '(poses captured earlier are stale)';
  }

  static String originMoved(JejakuGeoOrigin from, JejakuGeoOrigin to) {
    final meters = ViewerGeo.originDistanceMeters(from, to).toStringAsFixed(1);
    return 'moved ${meters}m (>${ViewerGeo.sceneResyncToleranceMeters}m): '
        'clearing session placements and re-syncing the scene';
  }

  static String selection({
    required String? focusedMemoryId,
    required int candidateCount,
    required Iterable<String> nativeIds,
    required Iterable<String> pinnedIds,
  }) {
    return 'focused=${focusedMemoryId ?? '-'} candidates=$candidateCount '
        'native=${ids(nativeIds)} pinned=${ids(pinnedIds)}';
  }

  static String planner(Iterable<String> gpsPlacedIds) {
    return 'gpsPlaced=${ids(gpsPlacedIds)}';
  }

  static String readiness({
    required bool canPlaceAnchors,
    required Iterable<String> issueNames,
  }) {
    return 'canPlace=$canPlaceAnchors issues=${issueNames.toList()}';
  }

  /// Where a frame's placement came from: a pose captured this session, the
  /// GPS planner, or its geospatial coordinates.
  static String placementSource({
    required String memoryId,
    required bool hasSessionPose,
    required bool plannedFromGps,
  }) {
    final source = hasSessionPose
        ? 'session-pose'
        : plannedFromGps
            ? 'gps-planner'
            : 'geo';
    return '$memoryId:$source';
  }

  /// Texture bytes cross the platform channel for every added or updated
  /// frame, so this is the first number to check when the viewer lags.
  static int textureSentKilobytes(JejakuMemorySceneSyncResult scene) {
    var bytes = 0;
    for (final placed in [...scene.added, ...scene.updated]) {
      bytes += (placed.memory.metadata['photoTextureByteLength'] as int?) ?? 0;
    }
    return bytes ~/ 1024;
  }

  static String sceneSync({
    required JejakuMemorySceneSyncResult scene,
    required Iterable<String> sources,
    required int tookMs,
  }) {
    String idsOf(List<JejakuPlacedMemory> placed) =>
        ids(placed.map((p) => p.memory.id));
    return 'sync took=${tookMs}ms '
        'textureSent=${textureSentKilobytes(scene)}KB '
        'deferred=${scene.isPlacementDeferred} '
        'added=${idsOf(scene.added)} updated=${idsOf(scene.updated)} '
        'removed=${idsOf(scene.removed)} active=${idsOf(scene.active)} '
        'sources=${ids(sources)}';
  }
}
