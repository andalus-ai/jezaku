import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/viewer_location.dart';
import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/trails/presentation/active_trail_route_presentation.dart';
import 'package:jejaku/features/trails/presentation/trail_presentation.dart';

void main() {
  final startedAt = DateTime.utc(2026, 12, 1, 9);

  ARTrailProgress progress({
    List<String> stops = const ['a', 'b', 'c'],
    required String current,
    required Set<String> completed,
    DateTime? startedAtOverride,
    DateTime? finishedAt,
  }) {
    return ARTrailProgress(
      session: ARTrailSession.fromMemoryIds(title: 'Old town', memoryIds: stops),
      currentMemoryId: current,
      completedMemoryIds: completed,
      startedAt: startedAtOverride ?? startedAt,
      finishedAt: finishedAt,
    );
  }

  ARTrailRoutePoint point(
    String id, {
    double? distance,
    double? bearing,
    bool isPrivate = false,
    bool needsReview = false,
    bool isWallLinked = false,
  }) {
    return ARTrailRoutePoint(
      memoryId: id,
      title: 'Stop ${id.toUpperCase()}',
      latitude: 0,
      longitude: 0,
      distanceFromOriginMeters: distance,
      bearingFromOriginDegrees: bearing,
      isPrivate: isPrivate,
      needsCalibrationReview: needsReview,
      isWallLinked: isWallLinked,
    );
  }

  ARTrailRoute routeOf(List<ARTrailRoutePoint> points) {
    return const ARTrailRouteService().routeFor(points: points);
  }

  group('canFinishTrail', () {
    test('is true only once every stop was reached', () {
      expect(canFinishTrail(progress(current: 'a', completed: {'a'})), isFalse);
      expect(
        canFinishTrail(progress(current: 'c', completed: {'a', 'b', 'c'})),
        isTrue,
      );
    });

    test('ignores reached ids that are not stops of the trail', () {
      expect(
        canFinishTrail(progress(current: 'a', completed: {'a', 'x', 'y'})),
        isFalse,
      );
    });
  });

  group('isSameActiveTrail', () {
    final expected = progress(current: 'a', completed: {'a'});

    test('accepts the same run, even after it advanced', () {
      expect(
        isSameActiveTrail(
          expected,
          progress(current: 'b', completed: {'a', 'b'}),
        ),
        isTrue,
      );
    });

    test('rejects no run, a finished run, a new start or another route', () {
      expect(isSameActiveTrail(expected, null), isFalse);
      expect(
        isSameActiveTrail(
          expected,
          progress(
            current: 'a',
            completed: {'a'},
            finishedAt: startedAt.add(const Duration(minutes: 5)),
          ),
        ),
        isFalse,
      );
      expect(
        isSameActiveTrail(
          expected,
          progress(
            current: 'a',
            completed: {'a'},
            startedAtOverride: startedAt.add(const Duration(minutes: 1)),
          ),
        ),
        isFalse,
      );
      expect(
        isSameActiveTrail(
          expected,
          progress(stops: const ['a', 'c'], current: 'a', completed: {'a'}),
        ),
        isFalse,
      );
    });
  });

  group('activeTrailRouteFor', () {
    final stopA = _memory('a', latitude: 0, longitude: 0);
    final stopB = _memory('b', latitude: 0.001, longitude: 0, isPrivate: true);
    const viewer = ViewerLocation(latitude: 0, longitude: 0, isLive: true);

    test('measures each stop from the viewer and flags wall stops', () {
      final route = activeTrailRouteFor(
        progress(stops: const ['a', 'b'], current: 'a', completed: {'a'}),
        {'a': stopA, 'b': stopB},
        {'b'},
        viewer,
      );

      expect([for (final p in route.points) p.memoryId], ['a', 'b']);
      expect(route.points[0].distanceFromOriginMeters, closeTo(0, 0.5));
      expect(route.points[1].distanceFromOriginMeters, closeTo(111, 1));
      expect(route.points[1].bearingFromOriginDegrees, closeTo(0, 0.5));
      expect(route.points[0].isWallLinked, isFalse);
      expect(route.points[1].isWallLinked, isTrue);
      expect(route.points[1].isPrivate, isTrue);
      expect(route.legs, hasLength(1));
    });

    test('leaves out stops whose memory is unknown', () {
      final route = activeTrailRouteFor(
        progress(current: 'a', completed: {'a'}),
        {'a': stopA, 'b': stopB},
        const {},
        viewer,
      );

      expect([for (final p in route.points) p.memoryId], ['a', 'b']);
    });
  });

  group('missing stops', () {
    final route = routeOf([
      point('a', distance: 10, bearing: 0),
      point('b', distance: 120, bearing: 45),
      point('c', distance: 300),
    ]);

    test('first missing point is the first stop not reached', () {
      expect(
        firstMissingRoutePoint(
          progress(current: 'c', completed: {'a', 'c'}),
          route,
        )?.memoryId,
        'b',
      );
      expect(
        firstMissingRoutePoint(
          progress(current: 'c', completed: {'a', 'b', 'c'}),
          route,
        ),
        isNull,
      );
    });

    test('is only flagged once the person stands on the last stop', () {
      expect(
        activeTrailMissingStopPoint(
          progress(current: 'c', completed: {'a', 'c'}),
          route,
        )?.memoryId,
        'b',
      );
      expect(
        activeTrailMissingStopPoint(
          progress(current: 'b', completed: {'a', 'b'}),
          route,
        ),
        isNull,
      );
      expect(
        activeTrailMissingStopPoint(
          progress(current: 'c', completed: {'a', 'b', 'c'}),
          route,
        ),
        isNull,
      );
    });

    test('labels carry distance and direction when known', () {
      expect(missingRoutePointLabel(route.points[1]), 'Missing Stop B - 120 m NE');
      expect(
        nextMissingStopLabel(route.points[1]),
        'Next missing Stop B - 120 m NE',
      );
    });

    test('labels drop the direction, then the distance, when unknown', () {
      expect(missingRoutePointLabel(route.points[2]), 'Missing Stop C - 300 m');
      expect(
        nextMissingStopLabel(route.points[2]),
        'Next missing Stop C - 300 m',
      );
      expect(missingRoutePointLabel(point('d')), 'Missing Stop D');
      expect(nextMissingStopLabel(point('d')), 'Next missing Stop D');
    });
  });

  group('stopContextLabel', () {
    test('joins distance, wall, private and review flags', () {
      expect(
        stopContextLabel(
          point(
            'a',
            distance: 42.5,
            bearing: 180,
            isWallLinked: true,
            isPrivate: true,
            needsReview: true,
          ),
        ),
        '42.5 m S - Wall stop - Private - Needs review',
      );
    });

    test('falls back to a generic label', () {
      expect(stopContextLabel(point('a')), 'Route stop');
      expect(stopContextLabel(point('a', distance: 8)), '8 m');
    });
  });

  group('progress labels', () {
    final route = routeOf([point('a'), point('b'), point('c')]);

    test('count missing stops when standing on the last stop', () {
      final p = progress(current: 'c', completed: {'a', 'c'});

      expect(
        trailProgressRemainingLabel(p, route),
        remainingStopCountLabel(p, whenComplete: 'Route complete'),
      );
      expect(trailProgressRemainingLabel(p, route), '1 stop left');
    });

    test('use route effort before the last stop', () {
      final p = progress(current: 'a', completed: {'a'});

      expect(
        trailProgressRemainingLabel(p, route),
        route.remainingEffortLabelFrom('a'),
      );
    });

    test('name the current stop, or its id when it is not on the route', () {
      expect(
        currentStopLabel(progress(current: 'b', completed: {'a', 'b'}), route),
        'Current Stop B',
      );
      expect(
        currentStopLabel(
          progress(current: 'z', completed: {'a'}),
          routeOf([point('a')]),
        ),
        'Current z',
      );
    });

    test('say how many stops block finishing', () {
      expect(
        activeTrailNotReadyMessage(progress(current: 'a', completed: {'a'})),
        '2 stops left before this trail can be finished.',
      );
      expect(
        activeTrailNotReadyMessage(
          progress(current: 'c', completed: {'a', 'c'}),
        ),
        '1 stop left before this trail can be finished.',
      );
    });
  });

  group('stop and leg status', () {
    final route = routeOf([point('a'), point('b'), point('c')]);

    test('a stop is current, completed, missing or upcoming', () {
      final onLast = progress(current: 'c', completed: {'a', 'c'});
      expect(
        activeTrailStopStatusFor(route.points[2], 2, onLast),
        ActiveTrailStopStatus.current,
      );
      expect(
        activeTrailStopStatusFor(route.points[0], 0, onLast),
        ActiveTrailStopStatus.completed,
      );
      expect(
        activeTrailStopStatusFor(route.points[1], 1, onLast),
        ActiveTrailStopStatus.missing,
      );

      final atStart = progress(current: 'a', completed: {'a'});
      expect(
        activeTrailStopStatusFor(route.points[1], 1, atStart),
        ActiveTrailStopStatus.upcoming,
      );
    });

    test('a leg is current, completed, a gap or upcoming', () {
      final atStart = progress(current: 'a', completed: {'a'});
      expect(
        activeTrailLegStatusFor(route.legs[0], atStart),
        ActiveTrailLegStatus.current,
      );
      expect(
        activeTrailLegStatusFor(route.legs[1], atStart),
        ActiveTrailLegStatus.upcoming,
      );

      final skipped = progress(current: 'c', completed: {'a', 'c'});
      expect(
        activeTrailLegStatusFor(route.legs[0], skipped),
        ActiveTrailLegStatus.upcoming,
      );
      expect(
        activeTrailLegStatusFor(route.legs[1], skipped),
        ActiveTrailLegStatus.gap,
      );

      final done = progress(current: 'c', completed: {'a', 'b', 'c'});
      expect(
        activeTrailLegStatusFor(route.legs[0], done),
        ActiveTrailLegStatus.completed,
      );
    });

    test('statuses have labels and only reached or missing stops an icon', () {
      expect(ActiveTrailStopStatus.upcoming.icon, isNull);
      expect(ActiveTrailStopStatus.current.icon, Icons.my_location);
      expect(ActiveTrailStopStatus.missing.actionLabel,
          'Missing before finish - go back');
      expect(ActiveTrailLegStatus.gap.label, 'Missing stop gap');
    });
  });
}

AnchorMemory _memory(
  String id, {
  required double latitude,
  required double longitude,
  bool isPrivate = false,
}) {
  return AnchorMemory(
    id: id,
    title: 'Memory $id',
    caption: 'Caption $id',
    distanceLabel: '7 m',
    capturedAgo: 'Just now',
    locationLabel: '$latitude, $longitude',
    latitude: latitude,
    longitude: longitude,
    reactions: 0,
    isPrivate: isPrivate,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 714.2,
      headingDegrees: 245,
      pitchDegrees: -2,
      rollDegrees: 0.4,
      gpsAccuracyMeters: 3.2,
      anchorType: 'Hybrid geo/orientation',
      captureSource: 'GPS + compass + gyro',
    ),
  );
}
