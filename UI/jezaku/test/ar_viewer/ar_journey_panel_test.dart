import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_journey_panel.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_next_stop_direction_cue.dart';
import 'package:jejaku/features/home/models/anchor_journey_step.dart';
import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';
import 'package:material_ui/material_ui.dart';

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

ARWall _wall(String id) {
  return ARWall(
    id: id,
    title: 'Wall $id',
    description: '',
    distanceLabel: '5 m',
    memberCount: 1,
    itemCount: 0,
    isPublic: true,
    isActive: true,
    items: const [],
  );
}

class _Calls {
  int previous = 0;
  int next = 0;
  int finish = 0;
  int sourceWall = 0;
  final extraWalls = <String>[];
  final missingStops = <String>[];
}

Widget _panel(
  _Calls calls, {
  AnchorJourneyStep? step,
  String? title,
  ARTrailProgress? progress,
  double heading = 0,
  ARWall? sourceWall,
  int? sourceWallStopCount,
  List<ARWall> extraWalls = const [],
  AnchorMemory? missingStop,
  String? missingStopSpatialLabel,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          child: ARJourneyPanel(
            step: step ?? _step(),
            title: title,
            trailProgress: progress,
            headingDegrees: heading,
            sourceWall: sourceWall,
            sourceWallStopCount: sourceWallStopCount,
            extraWalls: extraWalls,
            missingStopMemory: missingStop,
            missingStopSpatialLabel: missingStopSpatialLabel,
            onOpenSourceWall:
                sourceWall == null ? null : () => calls.sourceWall++,
            onOpenExtraWall: (wall) => calls.extraWalls.add(wall.id),
            onPrevious: () => calls.previous++,
            onNext: () => calls.next++,
            onOpenMissingStop: calls.missingStops.add,
            onFinish: () => calls.finish++,
          ),
        ),
      ),
    ),
  );
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  group('ARJourneyPanel', () {
    testWidgets('a plain journey shows only progress and navigation', (
      tester,
    ) async {
      final calls = _Calls();
      await tester.pumpWidget(_panel(calls));

      expect(find.text('Journey Stop 2 of 3'), findsOneWidget);
      expect(find.text('12 m north from your position'), findsOneWidget);
      expect(_key('ar_journey_timeline'), findsNothing);
      expect(_key('ar_journey_route_progress'), findsNothing);
      expect(_key('ar_journey_open_wall_button'), findsNothing);
      expect(_key('ar_journey_finish_button'), findsNothing);

      await tester.tap(_key('ar_journey_previous_button'));
      await tester.tap(_key('ar_journey_next_button'));
      expect([calls.previous, calls.next], [1, 1]);
    });

    testWidgets('a trail under way shows timeline, session and next leg', (
      tester,
    ) async {
      await tester.pumpWidget(
        _panel(_Calls(), title: 'Old town', progress: _progress({'a'})),
      );

      expect(find.text('Old town'), findsOneWidget);
      expect(_key('ar_journey_timeline'), findsOneWidget);
      expect(_key('ar_journey_timeline_completed_stop_1'), findsOneWidget);
      expect(_key('ar_journey_timeline_current_stop_2'), findsOneWidget);
      expect(_key('ar_journey_timeline_upcoming_stop_3'), findsOneWidget);
      expect(find.text('Session 1/3 reached'), findsOneWidget);
      expect(find.text(_step().nextLegLabel), findsOneWidget);
      expect(find.text(_step().remainingEffortLabel), findsOneWidget);
      expect(_key('ar_journey_direction_cue'), findsOneWidget);
      expect(find.text('Turn right toward east'), findsOneWidget);
      expect(_key('ar_journey_completion_cue'), findsNothing);
      expect(_key('ar_journey_route_incomplete'), findsNothing);
    });

    testWidgets('the direction cue follows the heading', (tester) async {
      await tester.pumpWidget(
        _panel(
          _Calls(),
          title: 'Old town',
          progress: _progress({'a'}),
          heading: 90,
        ),
      );

      expect(find.text('Ahead toward east'), findsOneWidget);
    });

    testWidgets('a completed trail offers to finish it', (tester) async {
      final calls = _Calls();
      await tester.pumpWidget(
        _panel(
          calls,
          title: 'Old town',
          step: _step(index: 2, hasNext: false),
          progress: _progress({'a', 'b', 'c'}, current: 'c'),
        ),
      );

      expect(find.text('Stop 3 of 3 - Trail complete'), findsOneWidget);
      expect(_key('ar_journey_completion_cue'), findsOneWidget);
      expect(find.text('All 3 stops reached'), findsOneWidget);
      expect(find.text('Route complete'), findsOneWidget);
      expect(_key('ar_journey_route_progress'), findsNothing);
      expect(_key('ar_journey_direction_cue'), findsNothing);

      await tester.tap(_key('ar_journey_finish_button'));
      expect(calls.finish, 1);
    });

    testWidgets('an incomplete trail points to the next missing stop', (
      tester,
    ) async {
      final calls = _Calls();
      await tester.pumpWidget(
        _panel(
          calls,
          title: 'Old town',
          step: _step(index: 2, hasNext: false),
          progress: _progress({'c'}, current: 'c'),
          missingStop: _memory('a', 'Stop A'),
          missingStopSpatialLabel: '8 m west',
        ),
      );

      expect(find.text('Stop 3 of 3 - 2 stops left'), findsOneWidget);
      expect(_key('ar_journey_route_incomplete'), findsOneWidget);
      expect(
        find.text('2 stops left - visit remaining stops before finishing'),
        findsOneWidget,
      );
      expect(find.text('Next missing Stop A - 8 m west'), findsOneWidget);
      expect(_key('ar_journey_finish_button'), findsNothing);
      expect(_key('ar_journey_timeline_missing_stop_1'), findsOneWidget);

      await tester.tap(_key('ar_journey_next_missing_stop_button'));
      expect(calls.missingStops, ['a']);
    });

    testWidgets('without a missing stop the cue has no shortcut', (
      tester,
    ) async {
      await tester.pumpWidget(
        _panel(
          _Calls(),
          title: 'Old town',
          step: _step(index: 2, hasNext: false),
          progress: _progress({'c'}, current: 'c'),
        ),
      );

      expect(_key('ar_journey_route_incomplete'), findsOneWidget);
      expect(_key('ar_journey_next_missing_stop'), findsNothing);
      expect(_key('ar_journey_next_missing_stop_button'), findsNothing);
    });

    testWidgets('shows the source wall with its coverage and opens it', (
      tester,
    ) async {
      final calls = _Calls();
      await tester.pumpWidget(
        _panel(
          calls,
          title: 'Old town',
          progress: _progress({'a'}),
          sourceWall: _wall('w1'),
          sourceWallStopCount: 2,
          extraWalls: [_wall('w2')],
        ),
      );

      expect(
        find.text('Wall context Wall w1 - 2/3 stops + 1 wall'),
        findsOneWidget,
      );
      await tester.tap(_key('ar_journey_source_wall_chip'));
      await tester.tap(_key('ar_journey_open_wall_button'));
      expect(calls.sourceWall, 2);

      expect(_key('ar_journey_extra_walls_row'), findsOneWidget);
      await tester.tap(_key('ar_journey_extra_wall_w2'));
      expect(calls.extraWalls, ['w2']);
    });

    testWidgets('the wall chip without coverage shows only the wall', (
      tester,
    ) async {
      await tester.pumpWidget(
        _panel(_Calls(), sourceWall: _wall('w1')),
      );

      expect(find.text('Wall context Wall w1'), findsOneWidget);
      expect(_key('ar_journey_extra_walls_row'), findsNothing);
    });
  });

  group('ARNextStopDirectionCue', () {
    testWidgets('is empty when the step has no next leg', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ARNextStopDirectionCue(
              step: _step(index: 2, hasNext: false),
              headingDegrees: 0,
            ),
          ),
        ),
      );

      expect(_key('ar_journey_direction_cue'), findsNothing);
    });

    testWidgets('words the turn toward the next stop', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ARNextStopDirectionCue(step: _step(), headingDegrees: 270),
          ),
        ),
      );

      expect(find.text('Behind you toward east'), findsOneWidget);
    });
  });
}
