import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/services/native_scene_diagnostics_policy.dart';

const _blocked = ARSessionReadiness(
  level: ARSessionReadinessLevel.blocked,
  label: 'Camera feed stale',
  detailLabel: 'Move the device slowly; restart AR if the view is frozen.',
  canPlaceAnchors: false,
  canCaptureSnapshot: false,
  canRecord: false,
  primaryIssue: ARSessionHealthIssue.staleCameraFrame,
);

final _startedAt = DateTime.utc(2026, 12, 3, 9);

ARMemorySceneDiagnostics _failed() {
  return ARMemorySceneDiagnostics.sessionStarted(
    sessionId: 'session-a',
    startedAt: _startedAt,
  ).withNativeSceneFailure(
    error: StateError('scene exploded'),
    failedAt: DateTime.utc(2026, 12, 3, 9, 5),
  );
}

ARMemorySceneDiagnostics _deferred() {
  return ARMemorySceneDiagnostics(
    sessionId: 'session-a',
    sessionStartedAt: _startedAt,
    nativePlacementReadiness: _blocked,
  );
}

void main() {
  group('diagnosticsForSession', () {
    test('keeps the diagnostics of the same session', () {
      final current = _failed();

      expect(
        identical(
          diagnosticsForSession(
            current,
            sessionId: 'session-a',
            startedAt: _startedAt,
          ),
          current,
        ),
        isTrue,
      );
    });

    test('starts a fresh record when the stored one is another session', () {
      final scoped = diagnosticsForSession(
        _failed(),
        sessionId: 'session-b',
        startedAt: DateTime.utc(2026, 12, 3, 10),
      );

      expect(scoped.sessionId, 'session-b');
      expect(scoped.sessionStartedAt, DateTime.utc(2026, 12, 3, 10));
      expect(scoped.hasNativeSceneFailure, isFalse);
    });
  });

  group('diagnosticsKeepingNativeFailure', () {
    test('a deferred sync does not wipe an earlier scene failure', () {
      final current = _failed();
      final merged = diagnosticsKeepingNativeFailure(
        current: current,
        next: _deferred(),
      );

      expect(merged.hasNativeSceneFailure, isTrue);
      expect(merged.nativeSceneFailureMessage, current.nativeSceneFailureMessage);
      expect(merged.nativeSceneFailedAt, current.nativeSceneFailedAt);
    });

    test('a sync that is not deferred replaces the failure', () {
      final next = ARMemorySceneDiagnostics.sessionStarted(
        sessionId: 'session-a',
        startedAt: _startedAt,
      );

      expect(
        identical(
          diagnosticsKeepingNativeFailure(current: _failed(), next: next),
          next,
        ),
        isTrue,
      );
    });

    test('without an earlier failure the new diagnostics are used as is', () {
      final next = _deferred();

      expect(
        identical(
          diagnosticsKeepingNativeFailure(
            current: ARMemorySceneDiagnostics.sessionStarted(
              sessionId: 'session-a',
              startedAt: _startedAt,
            ),
            next: next,
          ),
          next,
        ),
        isTrue,
      );
    });

    test('a new failure is not overwritten by the old one', () {
      final current = _failed();
      final next = _deferred().withNativeSceneFailure(
        error: StateError('another failure'),
        failedAt: DateTime.utc(2026, 12, 3, 9, 10),
      );

      final merged = diagnosticsKeepingNativeFailure(
        current: current,
        next: next,
      );

      expect(merged.nativeSceneFailedAt, DateTime.utc(2026, 12, 3, 9, 10));
    });
  });
}
