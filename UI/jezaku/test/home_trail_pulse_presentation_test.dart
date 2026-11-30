import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/presentation/trail_pulse_presentation.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';
import 'package:material_ui/material_ui.dart';

ARTrailAchievement _achievement(
  ARTrailAchievementId id, {
  int current = 1,
  int target = 10,
}) {
  return ARTrailAchievement(
    id: id,
    title: 'Goal ${id.name}',
    description: '',
    currentValue: current,
    targetValue: target,
    unitSingular: 'stop',
    unitPlural: 'stops',
  );
}

SavedARTrail _saved(String id) {
  return SavedARTrail(
    session: ARTrailSession.fromMemoryIds(
      title: id,
      memoryIds: [id, '${id}2'],
      source: ARTrailSource.nearby,
    ),
    savedAt: DateTime.utc(2026, 1, 1),
  );
}

ARTrailHistorySummary get _noHistory => ARTrailHistorySummary.from(const []);

ARTrailHistorySummary get _withHistory {
  return ARTrailHistorySummary.from([
    ARTrailProgress(
      session: ARTrailSession.fromMemoryIds(
        title: 'T',
        memoryIds: ['a', 'b'],
        source: ARTrailSource.nearby,
      ),
      currentMemoryId: 'b',
      completedMemoryIds: {'a', 'b'},
      startedAt: DateTime.utc(2026, 1, 1),
      finishedAt: DateTime.utc(2026, 1, 1, 0, 5),
    ),
  ]);
}

TrailPulseAction? _goalAction(
  ARTrailAchievementId id, {
  VoidCallback? onStartNearbyTrail,
  VoidCallback? onOpenProfile,
  ValueChanged<String>? onOpenRoute,
}) {
  return trailPulseGoalAction(
    achievements: [_achievement(id)],
    lifetimeStats: const ARTrailLifetimeStats.empty(),
    onStartNearbyTrail: onStartNearbyTrail,
    onOpenRoute: onOpenRoute ?? (_) {},
    onOpenProfile: onOpenProfile,
  );
}

void main() {
  group('hasTrailPulse', () {
    test('is false with no history, saved trails or unlocks', () {
      expect(
        hasTrailPulse(
          trailSummary: _noHistory,
          savedTrails: const [],
          recentUnlocks: const [],
        ),
        isFalse,
      );
    });

    test('is true with history, a saved trail or a recent unlock', () {
      expect(
        hasTrailPulse(
          trailSummary: _withHistory,
          savedTrails: const [],
          recentUnlocks: const [],
        ),
        isTrue,
      );
      expect(
        hasTrailPulse(
          trailSummary: _noHistory,
          savedTrails: [_saved('a')],
          recentUnlocks: const [],
        ),
        isTrue,
      );
      expect(
        hasTrailPulse(
          trailSummary: _noHistory,
          savedTrails: const [],
          recentUnlocks: [
            ARTrailAchievementUnlock(
              achievement: _achievement(ARTrailAchievementId.firstTrail),
              unlockedAt: DateTime.utc(2026, 1, 1),
            ),
          ],
        ),
        isTrue,
      );
    });
  });

  group('trailPulseStatsLabel', () {
    test('without history it is just the saved-trail count', () {
      expect(
        trailPulseStatsLabel(summary: _noHistory, savedTrails: const []),
        '0 saved trails',
      );
      expect(
        trailPulseStatsLabel(summary: _noHistory, savedTrails: [_saved('a')]),
        '1 saved trail',
      );
    });

    test('with history it leads with completed trails and reached stops', () {
      final summary = _withHistory;

      final label = trailPulseStatsLabel(
        summary: summary,
        savedTrails: [_saved('a'), _saved('b')],
      );

      expect(
        label,
        '${summary.completedTrailLabel} - ${summary.reachedStopLabel} - '
        '2 saved trails',
      );
    });
  });

  group('trailPulseGoalLabel', () {
    test('shows the next goal with its progress', () {
      final next = _achievement(ARTrailAchievementId.cameraExplorer, current: 3);

      expect(
        trailPulseGoalLabel(nextAchievement: next, latestUnlock: null),
        'Next Goal cameraExplorer - 3/10',
      );
    });

    test('falls back to the latest unlock, then to all complete', () {
      final unlock = ARTrailAchievementUnlock(
        achievement: _achievement(ARTrailAchievementId.firstTrail, current: 10),
        unlockedAt: DateTime.utc(2026, 1, 1),
      );

      expect(
        trailPulseGoalLabel(nextAchievement: null, latestUnlock: unlock),
        'Latest Goal firstTrail unlocked',
      );
      expect(
        trailPulseGoalLabel(nextAchievement: null, latestUnlock: null),
        'All trail goals complete',
      );
    });
  });

  group('trailPulseGoalAction', () {
    test('is null when every achievement is unlocked', () {
      final action = trailPulseGoalAction(
        achievements: [
          _achievement(ARTrailAchievementId.firstTrail, current: 10),
        ],
        lifetimeStats: const ARTrailLifetimeStats.empty(),
        onStartNearbyTrail: () {},
        onOpenRoute: (_) {},
        onOpenProfile: () {},
      );

      expect(action, isNull);
    });

    test('first trail and stop collector start a nearby trail', () {
      for (final id in [
        ARTrailAchievementId.firstTrail,
        ARTrailAchievementId.stopCollector,
      ]) {
        var started = 0;
        final action = _goalAction(id, onStartNearbyTrail: () => started++);

        expect(action?.icon, Icons.near_me_outlined);
        expect(action?.tooltip, 'Start nearby AR trail for Goal ${id.name}');
        action?.onPressed();
        expect(started, 1);
      }
    });

    test('they offer nothing when no nearby trail can be started', () {
      expect(_goalAction(ARTrailAchievementId.firstTrail), isNull);
      expect(_goalAction(ARTrailAchievementId.stopCollector), isNull);
    });

    test('camera and wall explorers open their routes', () {
      final opened = <String>[];

      final camera = _goalAction(
        ARTrailAchievementId.cameraExplorer,
        onOpenRoute: opened.add,
      );
      final walls = _goalAction(
        ARTrailAchievementId.wallExplorer,
        onOpenRoute: opened.add,
      );

      expect(camera?.tooltip, 'Open camera for Goal cameraExplorer');
      expect(walls?.tooltip, 'Open virtual walls for Goal wallExplorer');
      camera?.onPressed();
      walls?.onPressed();
      expect(opened, hasLength(2));
      expect(opened.first, isNot(opened.last));
    });

    test('route keeper opens the profile library, if it can', () {
      var opened = 0;

      final action = _goalAction(
        ARTrailAchievementId.routeKeeper,
        onOpenProfile: () => opened++,
      );

      expect(action?.tooltip, 'Open trail library for Goal routeKeeper');
      action?.onPressed();
      expect(opened, 1);
      expect(_goalAction(ARTrailAchievementId.routeKeeper), isNull);
    });

    test('source sampler always suggests something to try', () {
      final action = _goalAction(
        ARTrailAchievementId.sourceSampler,
        onStartNearbyTrail: () {},
      );

      expect(action, isNotNull);
      expect(action!.tooltip, endsWith('for Goal sourceSampler'));
    });
  });
}
