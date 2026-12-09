import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/services/ar_route_planner.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_spatial_journey_service.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

const _planner = ARRoutePlanner();

ARWall _wall(String id, String title, List<String> linked) {
  return ARWall(
    id: id,
    title: title,
    description: '',
    distanceLabel: '',
    memberCount: 0,
    itemCount: 0,
    isPublic: true,
    isActive: true,
    items: const [],
    linkedMemoryIds: linked,
  );
}

AnchorMemory _memory(String id) {
  return AnchorMemory(
    id: id,
    title: id,
    caption: '',
    distanceLabel: '',
    capturedAgo: '',
    locationLabel: '',
    latitude: -6.9175,
    longitude: 107.6191,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 0,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'geospatial',
      captureSource: 'device',
    ),
  );
}

List<ARMemoryProjection> _projections(List<String> ids) {
  return projectAnchorMemories(
    memories: [for (final id in ids) _memory(id)],
    viewerPose: const JejakuViewerPose(
      origin: JejakuGeoOrigin(latitude: -6.9175, longitude: 107.6191),
    ),
    onlyInRange: false,
  );
}

ARTrailProgress _progress(List<String> stops, Set<String> done) {
  return ARTrailProgress(
    session: ARTrailSession.fromMemoryIds(title: 'Trail', memoryIds: stops),
    currentMemoryId: stops.first,
    completedMemoryIds: done,
    startedAt: DateTime.utc(2026, 11, 25),
  );
}

void main() {
  group('focusedAnchor', () {
    test('finds the projection with that memory id', () {
      final anchors = _projections(['a', 'b']);

      expect(_planner.focusedAnchor(anchors, 'b')?.memory.id, 'b');
    });

    test('null id or an unknown id is null', () {
      final anchors = _projections(['a']);

      expect(_planner.focusedAnchor(anchors, null), isNull);
      expect(_planner.focusedAnchor(anchors, 'zzz'), isNull);
      expect(_planner.focusedAnchor(const [], 'a'), isNull);
    });
  });

  group('firstMissingTrailAnchor', () {
    test('is the first stop not completed yet', () {
      final anchors = _projections(['a', 'b', 'c']);
      final progress = _progress(['a', 'b', 'c'], {'a'});

      expect(_planner.firstMissingTrailAnchor(progress, anchors)?.memory.id,
          'b');
    });

    test('follows trail order, not completion order', () {
      final anchors = _projections(['a', 'b', 'c']);
      final progress = _progress(['a', 'b', 'c'], {'c'});

      expect(_planner.firstMissingTrailAnchor(progress, anchors)?.memory.id,
          'a');
    });

    test('null without progress, when finished, or when the stop is not loaded',
        () {
      final anchors = _projections(['a', 'b']);

      expect(_planner.firstMissingTrailAnchor(null, anchors), isNull);
      expect(
        _planner.firstMissingTrailAnchor(
          _progress(['a', 'b'], {'a', 'b'}),
          anchors,
        ),
        isNull,
      );
      expect(
        _planner.firstMissingTrailAnchor(_progress(['a', 'x'], {'a'}), anchors),
        isNull,
        reason: 'the missing stop is not among the projected anchors',
      );
    });
  });

  group('routeWalls', () {
    final walls = [
      _wall('w1', 'Zoo', ['a']),
      _wall('w2', 'Museum', ['a', 'b']),
      _wall('w3', 'Atrium', ['a']),
      _wall('w4', 'Elsewhere', ['q']),
    ];

    test('most covered first, ties by title, unrelated walls dropped', () {
      final result = _planner.routeWalls(walls, ['a', 'b']);

      expect([for (final w in result) w.id], ['w2', 'w3', 'w1']);
    });

    test('no route stops means no walls', () {
      expect(_planner.routeWalls(walls, const []), isEmpty);
    });

    test('duplicate stops are counted once', () {
      final result = _planner.routeWalls(walls, ['b', 'b', 'b']);

      expect([for (final w in result) w.id], ['w2']);
    });
  });

  group('sourceWall', () {
    final walls = [_wall('w1', 'One', ['a']), _wall('w2', 'Two', ['a', 'b'])];
    final route = _planner.routeWalls(walls, ['a', 'b']);

    test('a named source wall wins, and an unknown one is null', () {
      expect(
        _planner
            .sourceWall(
              walls,
              sourceWallId: 'w1',
              trailSession: null,
              routeWalls: route,
            )
            ?.id,
        'w1',
      );
      expect(
        _planner.sourceWall(
          walls,
          sourceWallId: 'gone',
          trailSession: ARTrailSession.fromMemoryIds(
            title: 'T',
            memoryIds: ['a', 'b'],
            source: ARTrailSource.camera,
          ),
          routeWalls: route,
        ),
        isNull,
        reason: 'a named wall that is missing must not fall back to a guess',
      );
    });

    test('a camera-started trail uses the best route wall', () {
      final session = ARTrailSession.fromMemoryIds(
        title: 'T',
        memoryIds: ['a', 'b'],
        source: ARTrailSource.camera,
      );

      expect(
        _planner
            .sourceWall(
              walls,
              sourceWallId: null,
              trailSession: session,
              routeWalls: route,
            )
            ?.id,
        'w2',
      );
      expect(
        _planner.sourceWall(
          walls,
          sourceWallId: null,
          trailSession: session,
          routeWalls: const [],
        ),
        isNull,
      );
    });

    test('other trails and no trail have no source wall', () {
      final custom =
          ARTrailSession.fromMemoryIds(title: 'T', memoryIds: ['a', 'b']);

      expect(
        _planner.sourceWall(
          walls,
          sourceWallId: null,
          trailSession: custom,
          routeWalls: route,
        ),
        isNull,
      );
      expect(
        _planner.sourceWall(
          walls,
          sourceWallId: null,
          trailSession: null,
          routeWalls: route,
        ),
        isNull,
      );
    });
  });

  group('trailStopNumbers', () {
    test('numbers stops from one in route order', () {
      expect(_planner.trailStopNumbers(['a', 'b', 'c']), {'a': 1, 'b': 2, 'c': 3});
    });

    test('no route means no numbers', () {
      expect(_planner.trailStopNumbers(const []), isEmpty);
    });

    test('a repeated stop keeps its latest position', () {
      expect(_planner.trailStopNumbers(['a', 'b', 'a']), {'a': 3, 'b': 2});
    });
  });

  group('resolveWalls', () {
    final walls = [
      _wall('w1', 'One', ['a']),
      _wall('w2', 'Two', ['a', 'b']),
      _wall('w3', 'Three', ['b']),
      _wall('w4', 'Elsewhere', ['q']),
    ];

    test('a named source wall is split out of the extra walls', () {
      final result = _planner.resolveWalls(
        walls,
        routeMemoryIds: ['a', 'b'],
        sourceWallId: 'w1',
        trailSession: null,
      );

      expect([for (final w in result.routeWalls) w.id], ['w2', 'w1', 'w3']);
      expect(result.sourceWall?.id, 'w1');
      expect([for (final w in result.extraWalls) w.id], ['w2', 'w3']);
    });

    test('without a source wall there are no extra walls', () {
      final result = _planner.resolveWalls(
        walls,
        routeMemoryIds: ['a', 'b'],
        sourceWallId: null,
        trailSession: null,
      );

      expect(result.sourceWall, isNull);
      expect(result.extraWalls, isEmpty);
      expect(result.routeWalls, isNotEmpty);
    });

    test('a camera trail takes the best route wall as its source', () {
      final result = _planner.resolveWalls(
        walls,
        routeMemoryIds: ['a', 'b'],
        sourceWallId: null,
        trailSession: ARTrailSession.fromMemoryIds(
          title: 'T',
          memoryIds: ['a', 'b'],
          source: ARTrailSource.camera,
        ),
      );

      expect(result.sourceWall?.id, 'w2');
      expect([for (final w in result.extraWalls) w.id], ['w1', 'w3']);
    });

    test('an empty route resolves to nothing', () {
      final result = _planner.resolveWalls(
        walls,
        routeMemoryIds: const [],
        sourceWallId: null,
        trailSession: null,
      );

      expect(result.routeWalls, isEmpty);
      expect(result.sourceWall, isNull);
      expect(result.extraWalls, isEmpty);
    });
  });

  group('journey helpers', () {
    final memories = [_memory('a'), _memory('b'), _memory('c')];

    test('journeyAnchors follows route order and skips unknown ids', () {
      final result = _planner.journeyAnchors(memories, ['c', 'zzz', 'a']);

      expect([for (final m in result) m.id], ['c', 'a']);
    });

    test('journeyAnchors is empty for an empty route', () {
      expect(_planner.journeyAnchors(memories, const []), isEmpty);
    });

    test('journeyStepFor finds the step for a memory, else null', () {
      final steps = const AnchorSpatialJourneyService().stepsFor(
        anchors: _planner.journeyAnchors(memories, ['b', 'a']),
        originLatitude: -6.9175,
        originLongitude: 107.6191,
        preserveAnchorOrder: true,
      );

      expect(_planner.journeyStepFor(steps, 'a')?.memory.id, 'a');
      expect(_planner.journeyStepFor(steps, 'c'), isNull);
      expect(_planner.journeyStepFor(const [], 'a'), isNull);
    });
  });

  group('activeAnchors', () {
    List<String> ids(List<ARMemoryProjection> list) =>
        [for (final a in list) a.memory.id];

    test('without a trail keeps the first eight anchors', () {
      final anchors = _projections([for (var i = 0; i < 12; i++) 'm$i']);

      final active = _planner.activeAnchors(
        anchors,
        trailStopNumbers: const {},
        routeMemoryIds: const [],
        focusedMemoryId: null,
      );

      expect(ids(active), ids(anchors.take(8).toList()));
    });

    test('adds the focused anchor when it would be cut', () {
      final anchors = _projections([for (var i = 0; i < 12; i++) 'm$i']);
      final cut = anchors.last.memory.id;

      final active = _planner.activeAnchors(
        anchors,
        trailStopNumbers: const {},
        routeMemoryIds: const [],
        focusedMemoryId: cut,
      );

      expect(active, hasLength(9));
      expect(active.last.memory.id, cut);
    });

    test('does not duplicate a focused anchor that is already active', () {
      final anchors = _projections(['a', 'b', 'c']);
      final focused = anchors.first.memory.id;

      final active = _planner.activeAnchors(
        anchors,
        trailStopNumbers: const {},
        routeMemoryIds: const [],
        focusedMemoryId: focused,
      );

      expect(ids(active), ids(anchors));
    });

    test('an unknown focused id adds nothing', () {
      final anchors = _projections(['a', 'b']);

      final active = _planner.activeAnchors(
        anchors,
        trailStopNumbers: const {},
        routeMemoryIds: const [],
        focusedMemoryId: 'zzz',
      );

      expect(ids(active), ids(anchors));
    });

    test('on a trail returns its stops in route order, not capped', () {
      final names = [for (var i = 0; i < 10; i++) 's$i'];
      final anchors = _projections([...names, 'extra']);
      final route = names.reversed.toList();

      final active = _planner.activeAnchors(
        anchors,
        trailStopNumbers: _planner.trailStopNumbers(route),
        routeMemoryIds: route,
        focusedMemoryId: null,
      );

      expect(ids(active), route);
    });

    test('on a trail skips stops that are not viewable', () {
      final anchors = _projections(['a', 'c']);

      final active = _planner.activeAnchors(
        anchors,
        trailStopNumbers: _planner.trailStopNumbers(['a', 'b', 'c']),
        routeMemoryIds: ['a', 'b', 'c'],
        focusedMemoryId: null,
      );

      expect(ids(active), ['a', 'c']);
    });
  });

  group('inRouteOrder', () {
    test('returns the route stops in route order', () {
      final anchors = _projections(['a', 'b', 'c']);

      final ordered = _planner.inRouteOrder(anchors, ['c', 'a']);

      expect([for (final a in ordered) a.memory.id], ['c', 'a']);
    });

    test('skips stops that are not viewable', () {
      final anchors = _projections(['a', 'c']);

      final ordered = _planner.inRouteOrder(anchors, ['a', 'b', 'c']);

      expect([for (final a in ordered) a.memory.id], ['a', 'c']);
    });

    test('is empty for no route', () {
      expect(_planner.inRouteOrder(_projections(['a']), const []), isEmpty);
    });
  });

  group('sheetAnchors', () {
    test('lists every anchor when there is no route', () {
      final anchors = _projections(['a', 'b']);

      expect(_planner.sheetAnchors(anchors, const []), same(anchors));
    });

    test('lists only the route stops, in route order, on a route', () {
      final anchors = _projections(['a', 'b', 'c']);

      final sheet = _planner.sheetAnchors(anchors, ['c', 'b']);

      expect([for (final a in sheet) a.memory.id], ['c', 'b']);
    });

    test('is empty when no route stop is viewable', () {
      final anchors = _projections(['a']);

      expect(_planner.sheetAnchors(anchors, ['x']), isEmpty);
    });
  });

  group('recenterTarget', () {
    test('prefers the focused anchor', () {
      final anchors = _projections(['a', 'b', 'c']);

      expect(_planner.recenterTarget(anchors, 'b')?.memory.id, 'b');
    });

    test('falls back to the first anchor when nothing is focused', () {
      final anchors = _projections(['a', 'b']);

      expect(_planner.recenterTarget(anchors, null)?.memory.id, 'a');
    });

    test('falls back to the first anchor when the focus is out of range', () {
      final anchors = _projections(['a', 'b']);

      expect(_planner.recenterTarget(anchors, 'zzz')?.memory.id, 'a');
    });

    test('is null with no anchors', () {
      expect(_planner.recenterTarget(const [], 'a'), isNull);
      expect(_planner.recenterTarget(const [], null), isNull);
    });
  });
}
