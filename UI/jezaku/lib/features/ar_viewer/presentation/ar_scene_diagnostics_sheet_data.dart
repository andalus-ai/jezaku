import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_session_report_comparison.dart';

/// What the scene diagnostics sheet derives from the live diagnostics, the
/// frames in the scene and the last capture, so the widgets only draw it.
class ARSceneDiagnosticsSheetData {
  const ARSceneDiagnosticsSheetData({
    required this.cloudAnchorIssues,
    required this.anchorMemoryIds,
    required this.latestCaptureSurfaceLabel,
    required this.latestCaptureDetailLabels,
    required this.latestCaptureSessionReport,
    required this.sessionReport,
    required this.sessionReportFacetLabels,
    required this.sessionReportHistory,
    required this.sessionReportLatestDiff,
  });

  factory ARSceneDiagnosticsSheetData.of({
    required ARMemorySceneDiagnostics diagnostics,
    required List<ARMemoryProjection> anchors,
    required ARCaptureDiagnostics? latestCapture,
  }) {
    final dedicatedLabels = <String?>{
      latestCapture?.captureCapabilityLabel,
      latestCapture?.captureReadinessGuidanceLabel,
    };
    final sessionReport = diagnostics.sessionDiagnosticsReport;
    return ARSceneDiagnosticsSheetData(
      cloudAnchorIssues: diagnostics.cloudAnchorIssuesFor(
        anchors.map((anchor) => anchor.memory),
      ),
      anchorMemoryIds: {for (final anchor in anchors) anchor.memory.id},
      latestCaptureSurfaceLabel: captureDiagnosticsExtraString(
        latestCapture,
        'localSurfacePoseLabel',
      ),
      latestCaptureDetailLabels: latestCapture?.metadataLabels
              .skip(1)
              .where((label) => !dedicatedLabels.contains(label))
              .take(4)
              .toList() ??
          const <String>[],
      latestCaptureSessionReport: captureSessionDiagnosticsReport(
        latestCapture,
      ),
      sessionReport: sessionReport,
      sessionReportFacetLabels: sessionReport?.queryResult
              .facetLabels(limitPerKind: 2)
              .take(3)
              .toList() ??
          const <String>[],
      sessionReportHistory: diagnostics
          .sessionDiagnosticsReportHistory.reversed
          .take(3)
          .toList(growable: false),
      sessionReportLatestDiff: ARSessionReportComparison.latestDiff(
        diagnostics,
      ),
    );
  }

  /// Frames in the scene whose cloud anchor failed.
  final List<ARMemoryCloudAnchorIssue> cloudAnchorIssues;

  /// Ids of the frames in the scene; only these can be focused from the sheet.
  final Set<String> anchorMemoryIds;

  final String? latestCaptureSurfaceLabel;

  /// Extra capture metadata, minus what already has its own row.
  final List<String> latestCaptureDetailLabels;

  final ARDiagnosticsReport? latestCaptureSessionReport;
  final ARDiagnosticsReport? sessionReport;
  final List<String> sessionReportFacetLabels;

  /// Newest first, at most three.
  final List<ARDiagnosticsReport> sessionReportHistory;

  final ARDiagnosticsReportDiff? sessionReportLatestDiff;
}

/// A trimmed string entry of a capture's `extra` map, or null.
String? captureDiagnosticsExtraString(
  ARCaptureDiagnostics? diagnostics,
  String key,
) {
  final value = diagnostics?.extra[key];
  if (value is! String) {
    return null;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// The session report stored with a capture, if it carries a readable one.
ARDiagnosticsReport? captureSessionDiagnosticsReport(
  ARCaptureDiagnostics? diagnostics,
) {
  return ARDiagnosticsReport.tryFromMap(
    diagnostics?.extra['sessionDiagnosticsReport'],
  );
}
