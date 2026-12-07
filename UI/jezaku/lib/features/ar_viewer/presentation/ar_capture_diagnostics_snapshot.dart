import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_capture_readiness_trend.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_session_report_comparison.dart';
import 'package:jejaku/features/ar_viewer/states/ar_capture_provider.dart';

/// The AR diagnostics stored with a snapshot or recording at the moment it is
/// taken, so a published frame can later explain how well AR was tracking.
abstract final class ARCaptureDiagnosticsSnapshot {
  /// Where the snapshot says it came from.
  static const source = 'jezaku_ar_viewer';

  /// Flat, JSON-friendly map of the scene [diagnostics] and the [captureState]
  /// as they are at [capturedAt].
  static Map<String, Object?> build({
    required ARMemorySceneDiagnostics diagnostics,
    required ARViewerCaptureState captureState,
    required DateTime capturedAt,
  }) {
    final unsupportedFeatureKeys =
        diagnostics.unsupportedSessionFeatureKeys.toList()..sort();
    final sessionReadiness = diagnostics.sessionReadiness;
    final nativePlacementReadiness = diagnostics.nativePlacementReadiness;
    final sessionHealthAssessment = diagnostics.sessionHealthAssessment;
    final sessionDiagnosticsReport = diagnostics.sessionDiagnosticsReport;
    final captureCapability = captureState.captureCapability;
    final latestReportDiff = ARSessionReportComparison.latestDiff(diagnostics);
    final captureReadinessTrend = ARCaptureReadinessTrend.evaluate(
      diagnostics,
      captureState,
    );
    return ARCaptureDiagnostics(
      capturedAt: capturedAt,
      source: source,
      sessionId: diagnostics.sessionId,
      sessionStartedAt: diagnostics.sessionStartedAt,
      lastSyncedAt: diagnostics.lastSyncedAt,
      hudStatusLabel: diagnostics.hudStatusLabel,
      detailStatusLabel: diagnostics.detailStatusLabel,
      syncStatusLabel: diagnostics.syncStatusLabel,
      sessionHealthStatusLabel: diagnostics.sessionHealthStatusLabel,
      sessionReadinessLabel: diagnostics.sessionReadinessLabel,
      nativePlacementStatusLabel: diagnostics.nativePlacementStatusLabel,
      cloudAnchorStatusLabel: diagnostics.cloudAnchorStatusLabel,
      cloudAnchorsEnabled: diagnostics.cloudAnchorsEnabled,
      activeMemoryCount: diagnostics.activeMemoryCount,
      sceneChangeCount: diagnostics.sceneChangeCount,
      hasNativeSceneFailure: diagnostics.hasNativeSceneFailure,
      hasCloudAnchorFailures: diagnostics.hasCloudAnchorFailures,
      unsupportedSessionFeatureKeys: unsupportedFeatureKeys,
      nativeSceneFailureMessage: diagnostics.nativeSceneFailureMessage,
      sessionReadiness: sessionReadiness,
      nativePlacementReadiness: nativePlacementReadiness,
      sessionHealthAssessment: sessionHealthAssessment,
      captureCapability: captureCapability,
      extra: <String, Object?>{
        if (sessionDiagnosticsReport != null)
          'sessionDiagnosticsReport': sessionDiagnosticsReport.toSyncableMap(),
        if (latestReportDiff != null)
          'sessionDiagnosticsReportDiff': latestReportDiff.toMap(),
        if (captureReadinessTrend != null)
          'captureReadinessTrendLabel': captureReadinessTrend.label,
        'runtimeDiagnosticsStatusLabel':
            diagnostics.runtimeDiagnosticsStatusLabel,
        'runtimeDiagnosticsDetailLabel':
            diagnostics.runtimeDiagnosticsDetailLabel,
        'hasRuntimeDiagnosticsIssue': diagnostics.hasRuntimeDiagnosticsIssue,
        if (diagnostics.runtimeDiagnosticsCode != null)
          'runtimeDiagnosticsCode': diagnostics.runtimeDiagnosticsCode,
        if (diagnostics.runtimeDiagnosticsSource != null)
          'runtimeDiagnosticsSource': diagnostics.runtimeDiagnosticsSource,
        if (diagnostics.runtimeDiagnosticsBackendLabel != null)
          'runtimeDiagnosticsBackendLabel':
              diagnostics.runtimeDiagnosticsBackendLabel,
        if (diagnostics.runtimeDiagnosticsGuidanceLabel != null)
          'runtimeDiagnosticsGuidanceLabel':
              diagnostics.runtimeDiagnosticsGuidanceLabel,
        if (diagnostics.hasModelPreflight)
          'modelPreflight': diagnostics.modelPreflight.toMap(),
      },
    ).toMap();
  }
}
