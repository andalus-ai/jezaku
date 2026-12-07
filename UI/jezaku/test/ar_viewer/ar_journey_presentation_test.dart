import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_journey_presentation.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';

AnchorMemory _memory(String id, String title) {
  return AnchorMemory(
    id: id,
    title: title,
    caption: '',
    distanceLabel: '12 m',
    capturedAgo: 'today',
    locationLabel: 'Bandung',
    latitude: -6.9,
    longitude: 107.6,
    reactions: 0,
    captureMetadata: const AnchorCaptureMetadata(
      altitudeMeters: 700,
      headingDegrees: 0,
      pitchDegrees: 0,
      rollDegrees: 0,
      gpsAccuracyMeters: 3,
      anchorType: 'geospatial',
      captureSource: 'test',
    ),
  );
}

AnchorJourneyStep _step({
  int index = 1,
  int total = 3,
  bool hasNext = true,
}) {
  final current = _memory('b', 'Stop B');
  return AnchorJourneyStep(
    point: AnchorMapPoint(
      memory: current,
      distanceMeters: 12,
      bearingDegrees: 0,
      directionLabel: 'north',
      radiusFraction: 0.5,
      eastFraction: 0,
      northFraction: 0.5,
    ),
    index: index,
    total: total,
    previousMemory: index > 0 ? _memory('a', 'Stop A') : null,
    nextMemory: hasNext ? _memory('c', 'Stop C') : null,
    nextLegDistanceMeters: hasNext ? 40 : null,
    nextLegBearingDegrees: hasNext ? 90 : null,
    nextLegDirectionLabel: hasNext ? 'east' : null,
    remainingDistanceMeters: hasNext ? 100 : 0,
  );
}

ARTrailProgress _progress(Set<String> completed, {String current = 'b'}) {
  return ARTrailProgress(
    session: ARTrailSession.fromMemoryIds(
      title: 'Old town',
      memoryIds: const ['a', 'b', 'c'],
    ),
    currentMemoryId: current,
    completedMemoryIds: completed,
    startedAt: DateTime.utc(2026, 12, 6, 9),
  );
}

void main() {
  group('ARJourneyStatus', () {
    test('a plain journey is not a source trail', () {
      final step = _step();
      final status = ARJourneyStatus.of(step: step, title: null, progress: null);

      expect(status.isSourceTrail, isFalse);
      expect(status.isRouteInProgress, isFalse);
      expect(status.headline(step, null), 'Journey Stop 2 of 3');
      expect(status.subtitle(step), '12 m north from your position');
    });

    test('a trail with stops ahead is in progress', () {
      final step = _step();
      final status = ARJourneyStatus.of(
        step: step,
        title: 'Old town',
        progress: _progress({'a'}),
      );

      expect(status.isSourceTrail, isTrue);
      expect(status.isRouteInProgress, isTrue);
      expect(status.headline(step, 'Old town'), 'Old town');
      expect(
        status.subtitle(step),
        'Stop 2 of 3 - 12 m north from your position',
      );
    });

    test('the last stop with everything reached completes the trail', () {
      final step = _step(index: 2, hasNext: false);
      final status = ARJourneyStatus.of(
        step: step,
        title: 'Old town',
        progress: _progress({'a', 'b', 'c'}, current: 'c'),
      );

      expect(status.isTrailComplete, isTrue);
      expect(status.hasUnreachedStopsAtEnd, isFalse);
      expect(status.isRouteInProgress, isFalse);
      expect(status.subtitle(step), 'Stop 3 of 3 - Trail complete');
    });

    test('the last stop with skipped stops is incomplete', () {
      final step = _step(index: 2, hasNext: false);
      final status = ARJourneyStatus.of(
        step: step,
        title: 'Old town',
        progress: _progress({'c'}, current: 'c'),
      );

      expect(status.isTrailComplete, isFalse);
      expect(status.hasUnreachedStopsAtEnd, isTrue);
      expect(status.unreachedStopCount, 2);
      expect(status.subtitle(step), 'Stop 3 of 3 - 2 stops left');
    });

    test('a trail without recorded progress counts as fully reached', () {
      final step = _step(index: 2, hasNext: false);
      final status = ARJourneyStatus.of(
        step: step,
        title: 'Old town',
        progress: null,
      );

      expect(status.isTrailComplete, isTrue);
      expect(status.unreachedStopCount, 0);
    });
  });

  group('labels', () {
    test('wallCoverageLabel', () {
      expect(
        wallCoverageLabel(stopCount: 1, totalStops: 3, extraWallCount: 0),
        '1/3 stop',
      );
      expect(
        wallCoverageLabel(stopCount: 2, totalStops: 3, extraWallCount: 1),
        '2/3 stops + 1 wall',
      );
      expect(
        wallCoverageLabel(stopCount: 2, totalStops: 3, extraWallCount: 2),
        '2/3 stops + 2 walls',
      );
      expect(
        wallCoverageLabel(stopCount: null, totalStops: 3, extraWallCount: 0),
        isNull,
      );
      expect(
        wallCoverageLabel(stopCount: 0, totalStops: 3, extraWallCount: 0),
        isNull,
      );
      expect(
        wallCoverageLabel(stopCount: 2, totalStops: 0, extraWallCount: 0),
        isNull,
      );
    });

    test('unreachedStopsLabel pluralises', () {
      expect(unreachedStopsLabel(1), '1 stop left');
      expect(unreachedStopsLabel(2), '2 stops left');
    });

    test('nextMissingStopLabel', () {
      final memory = _memory('a', 'Stop A');

      expect(nextMissingStopLabel(null, 'x'), isNull);
      expect(nextMissingStopLabel(memory, null), 'Next missing Stop A');
      expect(nextMissingStopLabel(memory, '  '), 'Next missing Stop A');
      expect(
        nextMissingStopLabel(memory, ' 8 m west '),
        'Next missing Stop A - 8 m west',
      );
    });
  });

  group('trail timeline', () {
    test('without progress, stops behind the current one are completed', () {
      expect(trailTimelineStatuses(_step(index: 1), null), [
        TrailTimelineStatus.completed,
        TrailTimelineStatus.current,
        TrailTimelineStatus.upcoming,
      ]);
    });

    test('with progress, skipped stops behind the current one are missing', () {
      expect(trailTimelineStatuses(_step(index: 2, hasNext: false), _progress({'b'}, current: 'c')), [
        TrailTimelineStatus.missing,
        TrailTimelineStatus.completed,
        TrailTimelineStatus.current,
      ]);
    });

    test('a recorded stop ahead of the current one is already completed', () {
      expect(trailTimelineStatuses(_step(index: 0), _progress({'c'}, current: 'a')), [
        TrailTimelineStatus.current,
        TrailTimelineStatus.upcoming,
        TrailTimelineStatus.completed,
      ]);
    });

    test('connectors are completed only between reached stops', () {
      final statuses = [
        TrailTimelineStatus.completed,
        TrailTimelineStatus.current,
        TrailTimelineStatus.upcoming,
      ];

      expect(isTrailConnectorCompleted(statuses, 0), isTrue);
      expect(isTrailConnectorCompleted(statuses, 1), isFalse);
    });

    test('keys and labels', () {
      expect(TrailTimelineStatus.missing.key, 'missing');
      expect(
        TrailTimelineStatus.missing.stopLabel(2),
        'Stop 2 missing before finish',
      );
      expect(TrailTimelineStatus.current.stopLabel(1), 'Stop 1 current');
      expect(TrailTimelineStatus.upcoming.isReached, isFalse);
    });
  });
}
