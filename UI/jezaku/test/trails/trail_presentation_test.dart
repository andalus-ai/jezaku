import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/app/navigation/app_routes.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/trail_presentation.dart';
import 'package:material_ui/material_ui.dart';

ARTrailAchievement _achievement(
  ARTrailAchievementId id, {
  required int current,
  int target = 10,
}) {
  return ARTrailAchievement(
    id: id,
    title: id.name,
    description: '',
    currentValue: current,
    targetValue: target,
    unitSingular: 'stop',
    unitPlural: 'stops',
  );
}

ARTrailProgress _progress({
  required List<String> stops,
  required Set<String> completed,
}) {
  return ARTrailProgress(
    session: ARTrailSession.fromMemoryIds(
      title: 'Trail',
      memoryIds: stops,
      source: ARTrailSource.nearby,
    ),
    currentMemoryId: stops.first,
    completedMemoryIds: completed,
    startedAt: DateTime.utc(2026, 1, 1),
  );
}

void main() {
  group('trailSourceIcon', () {
    test('every source has its own icon', () {
      final icons = {
        for (final source in ARTrailSource.values) trailSourceIcon(source),
      };

      expect(icons, hasLength(ARTrailSource.values.length));
    });

    test('known sources keep their icons', () {
      expect(trailSourceIcon(ARTrailSource.camera), Icons.photo_camera_outlined);
      expect(trailSourceIcon(ARTrailSource.virtualWall), Icons.view_in_ar_outlined);
      expect(trailSourceIcon(ARTrailSource.custom), Icons.route_outlined);
    });
  });

  group('routeForTrailSource', () {
    test('sends each source back to where it started', () {
      expect(routeForTrailSource(ARTrailSource.nearby), AppRoutes.root);
      expect(routeForTrailSource(ARTrailSource.camera), AppRoutes.camera);
      expect(routeForTrailSource(ARTrailSource.gallery), AppRoutes.gallery);
      expect(
        routeForTrailSource(ARTrailSource.virtualWall),
        AppRoutes.virtualWalls,
      );
      expect(routeForTrailSource(ARTrailSource.custom), AppRoutes.arViewer);
    });

    test('discovery, search and memory details all open search', () {
      for (final source in [
        ARTrailSource.discover,
        ARTrailSource.search,
        ARTrailSource.memoryDetails,
      ]) {
        expect(routeForTrailSource(source), AppRoutes.memorySearch);
      }
    });
  });

  group('nextTrailAchievement', () {
    test('is null when there are no achievements or all are unlocked', () {
      expect(nextTrailAchievement(const []), isNull);
      expect(
        nextTrailAchievement([
          _achievement(ARTrailAchievementId.firstTrail, current: 10),
        ]),
        isNull,
      );
    });

    test('picks the locked achievement closest to done', () {
      final next = nextTrailAchievement([
        _achievement(ARTrailAchievementId.firstTrail, current: 10),
        _achievement(ARTrailAchievementId.stopCollector, current: 2),
        _achievement(ARTrailAchievementId.cameraExplorer, current: 7),
        _achievement(ARTrailAchievementId.wallExplorer, current: 4),
      ]);

      expect(next?.id, ARTrailAchievementId.cameraExplorer);
    });

    test('on equal progress the earlier achievement wins', () {
      final next = nextTrailAchievement([
        _achievement(ARTrailAchievementId.stopCollector, current: 5),
        _achievement(ARTrailAchievementId.cameraExplorer, current: 5),
      ]);

      expect(next?.id, ARTrailAchievementId.stopCollector);
    });
  });

  group('remainingStopCountLabel', () {
    test('counts the stops left with the right plural', () {
      expect(
        remainingStopCountLabel(
          _progress(stops: ['a', 'b', 'c'], completed: {'a'}),
          whenComplete: 'done',
        ),
        '2 stops left',
      );
      expect(
        remainingStopCountLabel(
          _progress(stops: ['a', 'b'], completed: {'a'}),
          whenComplete: 'done',
        ),
        '1 stop left',
      );
    });

    test('uses the caller wording once every stop is reached', () {
      final progress = _progress(stops: ['a', 'b'], completed: {'a', 'b'});

      expect(
        remainingStopCountLabel(progress, whenComplete: 'ready to finish'),
        'ready to finish',
      );
      expect(
        remainingStopCountLabel(progress, whenComplete: 'Route complete'),
        'Route complete',
      );
    });

    test('ignores completed ids that are not on the route', () {
      expect(
        remainingStopCountLabel(
          _progress(stops: ['a', 'b'], completed: {'a', 'zzz'}),
          whenComplete: 'done',
        ),
        '1 stop left',
      );
    });
  });
}
