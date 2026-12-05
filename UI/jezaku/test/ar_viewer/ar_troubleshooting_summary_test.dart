import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_troubleshooting_summary.dart';

final _at = DateTime.utc(2026, 11, 25, 9);

ARMemorySceneDiagnostics _blockedSession() {
  return ARMemorySceneDiagnostics(
    sessionHealthAssessment: ARSessionHealthAssessment(
      snapshot: ARSessionHealthSnapshot(
        sampledAt: _at,
        lastCameraFrameAt: _at,
        trackingState: ARTrackingState.tracking,
        trackingFailureReason: null,
        planeCount: 0,
        trackedPlaneCount: 0,
        horizontalPlaneCount: 0,
        verticalPlaneCount: 0,
        anchorCount: 0,
        trackedAnchorCount: 0,
        nodeCount: 0,
        lightEstimateLux: null,
        lastLightEstimateAt: null,
      ),
      severity: ARSessionHealthSeverity.blocked,
      issues: const {},
      hudLabel: 'hud',
      statusLabel: 'Session blocked',
      detailLabel: 'Camera is not delivering frames',
    ),
  );
}

void main() {
  group('ARTroubleshootingSummary.evaluate', () {
    test('reports nothing for a quiet scene', () {
      expect(
        ARTroubleshootingSummary.evaluate(const ARMemorySceneDiagnostics()),
        isNull,
      );
    });

    test('a native scene failure is a fault carrying its message', () {
      final summary = ARTroubleshootingSummary.evaluate(
        const ARMemorySceneDiagnostics(
          nativeSceneFailureMessage: 'Scene sync failed',
        ),
      );

      expect(summary, isNotNull);
      expect(summary!.title, 'Scene synchronization issue');
      expect(summary.message, 'Scene sync failed');
      expect(summary.isDeviceLimitation, isFalse);
      expect(summary.actionLabel, 'TROUBLESHOOT · View details');
    });

    test('unsupported features alone are a device limitation, not a fault', () {
      final summary = ARTroubleshootingSummary.evaluate(
        const ARMemorySceneDiagnostics(
          unsupportedSessionFeatureKeys: {'unknown_feature'},
        ),
      );

      expect(summary, isNotNull);
      expect(summary!.title, 'Device capability limitation');
      expect(summary.message, contains('This device cannot provide:'));
      expect(summary.message, contains('unknown_feature'));
      expect(summary.message, contains('reduced capabilities'));
      expect(summary.isDeviceLimitation, isTrue);
      expect(summary.actionLabel, 'DEVICE LIMITATION · View details');
    });

    test('a fault outranks a device limitation', () {
      final summary = ARTroubleshootingSummary.evaluate(
        const ARMemorySceneDiagnostics(
          nativeSceneFailureMessage: 'Scene sync failed',
          unsupportedSessionFeatureKeys: {'unknown_feature'},
        ),
      );

      expect(summary!.title, 'Scene synchronization issue');
      expect(summary.isDeviceLimitation, isFalse);
    });

    test('an unhealthy session wins and uses its own status as the title', () {
      final summary = ARTroubleshootingSummary.evaluate(
        _blockedSession().copyWith(
          nativeSceneFailureMessage: 'Scene sync failed',
        ),
      );

      expect(summary!.title, 'Session blocked');
      expect(summary.isDeviceLimitation, isFalse);
    });
  });
}
