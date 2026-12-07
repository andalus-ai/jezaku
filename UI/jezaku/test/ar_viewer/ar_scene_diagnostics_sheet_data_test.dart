import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_scene_diagnostics_sheet_data.dart';
import 'package:jejaku/features/ar_viewer/services/ar_memory_scene_sync_service.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';

ARMemoryProjection _anchor({String id = 'a', String title = 'Old town frame'}) {
  final memory = AnchorMemory(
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
  return ARMemoryProjection(
    memory: memory,
    projection: JejakuAnchorProjection(
      anchor: memory.toJejakuGeoAnchor(),
      localPosition: const ARVector3(0, 0, -12),
      distanceMeters: 12,
      horizontalDistanceMeters: 12,
      bearingDegrees: 0,
      relativeHeadingDegrees: 0,
      relativePitchDegrees: 0,
      alignmentX: 0,
      alignmentY: 0,
      isInFront: true,
      isWithinFov: true,
      isWithinRange: true,
      assessment: const JejakuPlacementAssessment(
        quality: JejakuPlacementQuality.stable,
        score: 0.8,
      ),
    ),
  );
}

ARMemorySceneDiagnostics _diagnosticsWithFailedAnchor(String memoryId) {
  return ARMemorySceneDiagnostics(
    lastSyncedAt: DateTime.utc(2026, 5, 28, 12, 30),
    cloudAnchorsEnabled: true,
    activeMemoryCount: 1,
    cloudAnchorRecordMemoryIds: {memoryId},
    cloudAnchorResolutionFailureReasons: {
      memoryId: ARMemoryCloudAnchorResolutionFailureReason.nativeError,
    },
  );
}

void main() {
  group('ARSceneDiagnosticsSheetData.of', () {
    test('names affected anchors by their frame title', () {
      final data = ARSceneDiagnosticsSheetData.of(
        diagnostics: _diagnosticsWithFailedAnchor('a'),
        anchors: [_anchor(id: 'a', title: 'Courtyard sketch')],
        latestCapture: null,
      );

      expect(data.cloudAnchorIssues, hasLength(1));
      expect(data.cloudAnchorIssues.single.title, 'Courtyard sketch');
      expect(data.anchorMemoryIds, {'a'});
    });

    test('keeps issues for frames that left the scene but cannot focus them',
        () {
      final data = ARSceneDiagnosticsSheetData.of(
        diagnostics: _diagnosticsWithFailedAnchor('gone'),
        anchors: [_anchor(id: 'a')],
        latestCapture: null,
      );

      expect(data.cloudAnchorIssues.single.memoryId, 'gone');
      expect(data.cloudAnchorIssues.single.title, 'gone');
      expect(data.anchorMemoryIds.contains('gone'), isFalse);
    });

    test('has no capture or report data without a capture or report', () {
      final data = ARSceneDiagnosticsSheetData.of(
        diagnostics: ARMemorySceneDiagnostics(
          lastSyncedAt: DateTime.utc(2026, 5, 28, 12),
        ),
        anchors: const [],
        latestCapture: null,
      );

      expect(data.cloudAnchorIssues, isEmpty);
      expect(data.latestCaptureSurfaceLabel, isNull);
      expect(data.latestCaptureDetailLabels, isEmpty);
      expect(data.latestCaptureSessionReport, isNull);
      expect(data.sessionReport, isNull);
      expect(data.sessionReportFacetLabels, isEmpty);
      expect(data.sessionReportHistory, isEmpty);
    });

    test('reads the surface label stored with the latest capture', () {
      final data = ARSceneDiagnosticsSheetData.of(
        diagnostics: ARMemorySceneDiagnostics(),
        anchors: const [],
        latestCapture: ARCaptureDiagnostics(
          capturedAt: DateTime.utc(2026, 5, 28),
          extra: const {'localSurfacePoseLabel': '  Wall, facing north  '},
        ),
      );

      expect(data.latestCaptureSurfaceLabel, 'Wall, facing north');
    });
  });

  group('captureDiagnosticsExtraString', () {
    final capture = ARCaptureDiagnostics(
      capturedAt: DateTime.utc(2026, 5, 28),
      extra: const {'blank': '   ', 'number': 4, 'label': ' ok '},
    );

    test('trims strings', () {
      expect(captureDiagnosticsExtraString(capture, 'label'), 'ok');
    });

    test('returns null for blank, non-string, missing or absent values', () {
      expect(captureDiagnosticsExtraString(capture, 'blank'), isNull);
      expect(captureDiagnosticsExtraString(capture, 'number'), isNull);
      expect(captureDiagnosticsExtraString(capture, 'missing'), isNull);
      expect(captureDiagnosticsExtraString(null, 'label'), isNull);
    });
  });

  group('captureSessionDiagnosticsReport', () {
    test('is null without a stored or readable report', () {
      expect(captureSessionDiagnosticsReport(null), isNull);
      expect(
        captureSessionDiagnosticsReport(
          ARCaptureDiagnostics(capturedAt: DateTime.utc(2026, 5, 28)),
        ),
        isNull,
      );
      expect(
        captureSessionDiagnosticsReport(
          ARCaptureDiagnostics(
            capturedAt: DateTime.utc(2026, 5, 28),
            extra: const {'sessionDiagnosticsReport': 'garbage'},
          ),
        ),
        isNull,
      );
    });
  });
}
