import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_capture_diagnostics_snapshot.dart';
import 'package:jejaku/features/ar_viewer/states/ar_capture_provider.dart';

void main() {
  final capturedAt = DateTime.utc(2026, 5, 28, 9, 30);

  Map<String, Object?> build(ARMemorySceneDiagnostics diagnostics) {
    return ARCaptureDiagnosticsSnapshot.build(
      diagnostics: diagnostics,
      captureState: const ARViewerCaptureState(),
      capturedAt: capturedAt,
    );
  }

  test('records who took the capture, when, and the session it belongs to', () {
    final map = build(
      ARMemorySceneDiagnostics(
        sessionId: 'session-1',
        sessionStartedAt: DateTime.utc(2026, 5, 28, 9),
        lastSyncedAt: DateTime.utc(2026, 5, 28, 9, 29),
        cloudAnchorsEnabled: true,
        activeMemoryCount: 3,
      ),
    );

    expect(map['source'], ARCaptureDiagnosticsSnapshot.source);
    expect(map['source'], 'jezaku_ar_viewer');
    expect(map['capturedAt'], capturedAt.toIso8601String());
    expect(map['sessionId'], 'session-1');
    expect(map['sessionStartedAt'], '2026-05-28T09:00:00.000Z');
    expect(map['lastSyncedAt'], '2026-05-28T09:29:00.000Z');
    expect(map['cloudAnchorsEnabled'], isTrue);
    expect(map['activeMemoryCount'], 3);
  });

  test('copies the status labels the scene diagnostics show', () {
    final diagnostics = ARMemorySceneDiagnostics(
      lastSyncedAt: DateTime.utc(2026, 5, 28, 9, 29),
    );
    final map = build(diagnostics);

    expect(map['hudStatusLabel'], diagnostics.hudStatusLabel);
    expect(map['detailStatusLabel'], diagnostics.detailStatusLabel);
    expect(map['syncStatusLabel'], diagnostics.syncStatusLabel);
    expect(map['hasNativeSceneFailure'], diagnostics.hasNativeSceneFailure);
    expect(map['hasCloudAnchorFailures'], diagnostics.hasCloudAnchorFailures);
  });

  test('lists unsupported session features in a stable order', () {
    final map = build(
      const ARMemorySceneDiagnostics(
        unsupportedSessionFeatureKeys: {'depth', 'cloudAnchors', 'faces'},
      ),
    );

    expect(
      map['unsupportedSessionFeatureKeys'],
      ['cloudAnchors', 'depth', 'faces'],
    );
  });

  test('carries runtime diagnostics in the extra section', () {
    final diagnostics = const ARMemorySceneDiagnostics();
    final map = build(diagnostics);

    expect(
      map['runtimeDiagnosticsStatusLabel'],
      diagnostics.runtimeDiagnosticsStatusLabel,
    );
    expect(
      map['runtimeDiagnosticsDetailLabel'],
      diagnostics.runtimeDiagnosticsDetailLabel,
    );
    expect(
      map['hasRuntimeDiagnosticsIssue'],
      diagnostics.hasRuntimeDiagnosticsIssue,
    );
  });

  test('leaves out optional extras that have nothing to say', () {
    final map = build(const ARMemorySceneDiagnostics());

    expect(map.containsKey('sessionDiagnosticsReport'), isFalse);
    expect(map.containsKey('sessionDiagnosticsReportDiff'), isFalse);
    expect(map.containsKey('captureReadinessTrendLabel'), isFalse);
    expect(map.containsKey('modelPreflight'), isFalse);
    expect(map.containsKey('runtimeDiagnosticsCode'), isFalse);
  });
}
