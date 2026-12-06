import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_diagnostics_labels.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_scene_diagnostics_sheet_data.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_session_report_comparison.dart';
import 'package:jejaku/features/ar_viewer/services/ar_debug_log.dart';
import 'package:jejaku/features/ar_viewer/services/ar_diagnostics_presentation.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_debug_log_controls.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_diagnostics_tiles.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// Small caps heading with a rule, starting a block of the diagnostics sheet.
class ARDiagnosticsSectionHeading extends StatelessWidget {
  const ARDiagnosticsSectionHeading(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: JzSpacing.lg, bottom: JzSpacing.sm),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              color: colors.primary,
              fontSize: JzTypography.caption,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(width: JzSpacing.md),
          Expanded(
            child: Divider(color: colors.outlineVariant, height: 1),
          ),
        ],
      ),
    );
  }
}

/// Session, tracking, readiness and placement status.
class ARSceneOverviewSection extends StatelessWidget {
  const ARSceneOverviewSection({
    super.key,
    required this.diagnostics,
  });

  final ARMemorySceneDiagnostics diagnostics;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
      const ARDiagnosticsSectionHeading('OVERVIEW'),
      DiagnosticsRow(
        icon: Icons.timeline,
        label: 'Session',
        value: diagnostics.sessionStatusLabel,
      ),
      DiagnosticsRow(
        icon: ARDiagnosticsPresentation.sessionHealthIcon(diagnostics),
        label: 'Tracking',
        value: diagnostics.sessionHealthStatusLabel,
        valueColor: diagnostics.hasSessionHealthIssue
            ? ARDiagnosticsPresentation.sessionHealthColor(diagnostics, colors)
            : null,
      ),
      if (diagnostics.sessionReadiness != null)
        DiagnosticsRow(
          icon: Icons.fact_check_outlined,
          label: 'Readiness',
          value: diagnostics.sessionReadinessLabel,
          valueColor: diagnostics.isSessionReadyForPlacement
              ? null
              : ARDiagnosticsPresentation.sessionHealthColor(diagnostics, colors),
        ),
      DiagnosticsRow(
        icon: Icons.add_location_alt_outlined,
        label: 'Placement',
        value: diagnostics.nativePlacementStatusLabel,
        valueColor: diagnostics.isNativePlacementDeferred
            ? ARDiagnosticsPresentation.sessionHealthColor(diagnostics, colors)
            : null,
      ),
      if (diagnostics.hasSessionHealthIssue &&
          diagnostics.sessionHealthGuidance != null)
        DiagnosticsRow(
          icon: Icons.tips_and_updates_outlined,
          label: 'Guidance',
          value: diagnostics.sessionHealthGuidanceLabel,
          valueColor: ARDiagnosticsPresentation.sessionHealthColor(diagnostics, colors),
        ),
      ],
    );
  }
}

/// Session configuration, native sync and scene changes.
class ARSceneRuntimeSection extends StatelessWidget {
  const ARSceneRuntimeSection({
    super.key,
    required this.diagnostics,
  });

  final ARMemorySceneDiagnostics diagnostics;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
      const ARDiagnosticsSectionHeading('RUNTIME & SYNCHRONIZATION'),
      DiagnosticsRow(
        icon: Icons.tune,
        label: 'Config',
        value: diagnostics.sessionConfigStatusLabel,
        valueColor: diagnostics.hasSessionConfigDowngrades
            ? colors.tertiary
            : null,
      ),
      DiagnosticsRow(
        icon: Icons.sensors,
        label: 'Sync',
        value: diagnostics.syncStatusLabel,
        valueColor: diagnostics.hasNativeSceneFailure
            ? colors.error
            : null,
      ),
      if (diagnostics.hasNativeSceneFailure)
        DiagnosticsRow(
          icon: Icons.error_outline,
          label: 'Native error',
          value: diagnostics.nativeSceneFailureMessage ??
              'Unknown native scene sync error',
          valueColor: colors.error,
        ),
      DiagnosticsRow(
        icon: Icons.view_in_ar,
        label: 'Scene',
        value: diagnostics.sceneChangeLabel,
      ),
      ],
    );
  }
}

/// Model preflight, cloud anchors, retries and maintenance.
class ARSceneAssetsSection extends StatelessWidget {
  const ARSceneAssetsSection({
    super.key,
    required this.diagnostics,
  });

  final ARMemorySceneDiagnostics diagnostics;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
      const ARDiagnosticsSectionHeading('ASSETS & CACHE'),
      if (diagnostics.hasModelPreflight)
        DiagnosticsRow(
          icon: Icons.view_in_ar_outlined,
          label: 'Models',
          value: diagnostics.modelPreflightStatusLabel,
          valueColor: diagnostics.hasModelPreflightIssues
              ? colors.tertiary
              : null,
        ),
      if (diagnostics.modelPreflight.hasRevalidatedModels)
        DiagnosticsRow(
          icon: Icons.cached_outlined,
          label: 'Model net',
          value: ARDiagnosticsLabels.modelRevalidation(diagnostics),
        ),
      if (diagnostics.modelPreflight.hasStaleCacheFallbacks)
        DiagnosticsRow(
          icon: Icons.cloud_off_outlined,
          label: 'Model cache',
          value: ARDiagnosticsLabels.modelStaleCacheFallback(
            diagnostics,
          ),
          valueColor: colors.tertiary,
        ),
      DiagnosticsRow(
        icon: Icons.cloud_queue,
        label: 'Cloud',
        value: diagnostics.cloudAnchorStatusLabel,
        valueColor: diagnostics.hasCloudAnchorFailures
            ? colors.error
            : null,
      ),
      DiagnosticsRow(
        icon: Icons.sync,
        label: 'Retry',
        value: diagnostics.retryStatusLabel,
      ),
      DiagnosticsRow(
        icon: Icons.event_available,
        label: 'Care',
        value: diagnostics.maintenanceStatusLabel,
      ),
      ],
    );
  }
}

/// The live session report with its history, trend and a copy button.
class ARSceneSessionReportSection extends StatelessWidget {
  const ARSceneSessionReportSection({
    super.key,
    required this.diagnostics,
    required this.data,
    required this.onCopy,
  });

  final ARMemorySceneDiagnostics diagnostics;
  final ARSceneDiagnosticsSheetData data;
  final ValueChanged<ARDiagnosticsReport> onCopy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sessionDiagnosticsReport = data.sessionReport;
    final sessionDiagnosticsLatestDiff = data.sessionReportLatestDiff;
    final sessionDiagnosticsHistoryReports = data.sessionReportHistory;
    final sessionDiagnosticsLatestWarning =
        sessionDiagnosticsReport?.latestWarning;
    final sessionDiagnosticsReportFacetLabels = data.sessionReportFacetLabels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
      if (sessionDiagnosticsReport != null) ...[
        const ARDiagnosticsSectionHeading('REPORTS & HISTORY'),
        Text(
          'Live session report',
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: JzSpacing.sm),
        DiagnosticsRow(
          icon: Icons.monitor_heart_outlined,
          label: 'Report',
          value: sessionDiagnosticsReport.statusLabel,
          valueColor: ARSessionReportComparison.warningColor(
            sessionDiagnosticsReport,
          ),
        ),
        DiagnosticsRow(
          icon: Icons.memory_outlined,
          label: 'Runtime',
          value: diagnostics.runtimeDiagnosticsStatusLabel,
          valueColor: diagnostics.hasRuntimeDiagnosticsIssue
              ? ARSessionReportComparison.warningColor(
                  sessionDiagnosticsReport,
                )
              : null,
        ),
        if (diagnostics.hasRuntimeDiagnosticsIssue)
          DiagnosticsRow(
            icon: Icons.info_outline,
            label: 'Runtime detail',
            value: diagnostics.runtimeDiagnosticsDetailLabel,
            valueColor: ARSessionReportComparison.warningColor(
              sessionDiagnosticsReport,
            ),
          ),
        if (diagnostics.runtimeDiagnosticsGuidanceLabel != null)
          DiagnosticsRow(
            icon: Icons.tips_and_updates_outlined,
            label: 'Runtime action',
            value: diagnostics.runtimeDiagnosticsGuidanceLabel!,
            valueColor: ARSessionReportComparison.warningColor(
              sessionDiagnosticsReport,
            ),
          ),
        DiagnosticsRow(
          icon: Icons.event_note_outlined,
          label: 'Events',
          value: ARDiagnosticsLabels.reportEvents(
            sessionDiagnosticsReport,
          ),
        ),
        DiagnosticsRow(
          icon: Icons.schedule,
          label: 'Generated',
          value: ARDiagnosticsLabels.time(
            sessionDiagnosticsReport.generatedAt,
          ),
        ),
        if (diagnostics.hasSessionDiagnosticsReportHistory)
          DiagnosticsRow(
            icon: Icons.history,
            label: 'History',
            value: diagnostics
                .sessionDiagnosticsReportHistoryStatusLabel,
          ),
        if (sessionDiagnosticsLatestDiff != null &&
            sessionDiagnosticsLatestDiff.hasChanges)
          DiagnosticsRow(
            icon: Icons.compare_arrows,
            label: 'Trend',
            value: sessionDiagnosticsLatestDiff.statusLabel,
            valueColor: ARSessionReportComparison.diffColor(
              sessionDiagnosticsLatestDiff,
            ),
          ),
        for (var index = 0;
            index < sessionDiagnosticsHistoryReports.length;
            index += 1)
          DiagnosticsRow(
            icon: Icons.timeline,
            label: ARDiagnosticsLabels.historyRow(index),
            value: ARDiagnosticsLabels.historyReport(
              sessionDiagnosticsHistoryReports[index],
            ),
            valueColor: ARSessionReportComparison.warningColor(
              sessionDiagnosticsHistoryReports[index],
            ),
          ),
        if (sessionDiagnosticsLatestWarning != null)
          DiagnosticsRow(
            icon: Icons.warning_amber,
            label: 'Latest warning',
            value: sessionDiagnosticsLatestWarning.displayLabel,
            valueColor: ARSessionReportComparison.warningColor(
              sessionDiagnosticsReport,
            ),
          ),
        for (final label in sessionDiagnosticsReportFacetLabels)
          DiagnosticsRow(
            icon: Icons.label_outline,
            label: 'Facet',
            value: label,
          ),
        const SizedBox(height: JzSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey(
              'ar_scene_diagnostics_session_report_copy_button',
            ),
            onPressed: () => onCopy(
              sessionDiagnosticsReport,
            ),
            icon: const Icon(Icons.content_copy),
            label: const Text('Copy session report'),
          ),
        ),
      ],
      ],
    );
  }
}

/// The last capture's diagnostics, with its stored session report.
class ARSceneLastCaptureSection extends StatelessWidget {
  const ARSceneLastCaptureSection({
    super.key,
    required this.latestCaptureDiagnostics,
    required this.data,
    required this.onCopy,
  });

  final ARCaptureDiagnostics? latestCaptureDiagnostics;
  final ARSceneDiagnosticsSheetData data;
  final ValueChanged<ARCaptureDiagnostics> onCopy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final latestCaptureDiagnostics = this.latestCaptureDiagnostics;
    final latestCaptureSurfaceLabel = data.latestCaptureSurfaceLabel;
    final latestCaptureDetailLabels = data.latestCaptureDetailLabels;
    final latestCaptureSessionDiagnosticsReport =
        data.latestCaptureSessionReport;
    final latestCaptureSessionDiagnosticsLatestWarning =
        latestCaptureSessionDiagnosticsReport?.latestWarning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
      if (latestCaptureDiagnostics != null) ...[
        const ARDiagnosticsSectionHeading('LAST CAPTURE'),
        Text(
          'Last capture diagnostics',
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: JzSpacing.sm),
        DiagnosticsRow(
          icon: Icons.add_a_photo_outlined,
          label: 'Capture',
          value: latestCaptureDiagnostics.summaryLabel,
          valueColor: latestCaptureDiagnostics
                      .hasNativeSceneFailure ||
                  latestCaptureDiagnostics.hasCloudAnchorFailures
              ? colors.error
              : null,
        ),
        DiagnosticsRow(
          icon: Icons.schedule,
          label: 'Captured',
          value: ARDiagnosticsLabels.time(
            latestCaptureDiagnostics.capturedAt,
          ),
        ),
        if (latestCaptureDiagnostics.captureCapabilityLabel !=
            null)
          DiagnosticsRow(
            icon: Icons.verified_outlined,
            label: 'Capture gate',
            value:
                latestCaptureDiagnostics.captureCapabilityLabel!,
          ),
        if (latestCaptureDiagnostics
                .captureReadinessGuidanceLabel !=
            null)
          DiagnosticsRow(
            icon: Icons.tips_and_updates_outlined,
            label: 'Capture hint',
            value: latestCaptureDiagnostics
                .captureReadinessGuidanceLabel!,
          ),
        DiagnosticsRow(
          icon: Icons.input,
          label: 'Source',
          value: latestCaptureDiagnostics.source,
        ),
        if (latestCaptureSurfaceLabel != null)
          DiagnosticsRow(
            icon: Icons.wallpaper_outlined,
            label: 'Surface',
            value: latestCaptureSurfaceLabel,
          ),
        for (final label in latestCaptureDetailLabels)
          DiagnosticsRow(
            icon: Icons.label_outline,
            label: 'Detail',
            value: label,
          ),
        if (latestCaptureSessionDiagnosticsReport != null) ...[
          const SizedBox(height: 10),
          Text(
            'Captured session report',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: JzSpacing.sm),
          DiagnosticsRow(
            icon: Icons.monitor_heart_outlined,
            label: 'Report',
            value:
                latestCaptureSessionDiagnosticsReport.statusLabel,
            valueColor: ARSessionReportComparison.warningColor(
              latestCaptureSessionDiagnosticsReport,
            ),
          ),
          DiagnosticsRow(
            icon: Icons.event_note_outlined,
            label: 'Events',
            value: ARDiagnosticsLabels.reportEvents(
              latestCaptureSessionDiagnosticsReport,
            ),
          ),
          DiagnosticsRow(
            icon: Icons.schedule,
            label: 'Generated',
            value: ARDiagnosticsLabels.time(
              latestCaptureSessionDiagnosticsReport.generatedAt,
            ),
          ),
          if (latestCaptureSessionDiagnosticsLatestWarning !=
              null)
            DiagnosticsRow(
              icon: Icons.warning_amber,
              label: 'Latest warning',
              value: latestCaptureSessionDiagnosticsLatestWarning
                  .displayLabel,
              valueColor: ARSessionReportComparison.warningColor(
                latestCaptureSessionDiagnosticsReport,
              ),
            ),
        ],
        const SizedBox(height: JzSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey(
              'ar_scene_diagnostics_capture_copy_button',
            ),
            onPressed: () => onCopy(
              latestCaptureDiagnostics,
            ),
            icon: const Icon(Icons.content_copy),
            label: const Text('Copy capture diagnostics'),
          ),
        ),
      ],
      ],
    );
  }
}

/// Frames whose cloud anchor failed, each focusable from the sheet.
class ARSceneAffectedAnchorsSection extends StatelessWidget {
  const ARSceneAffectedAnchorsSection({
    super.key,
    required this.data,
    required this.onFocusMemory,
  });

  final ARSceneDiagnosticsSheetData data;
  final ValueChanged<String> onFocusMemory;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final cloudAnchorIssues = data.cloudAnchorIssues;
    final anchorMemoryIds = data.anchorMemoryIds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
      if (cloudAnchorIssues.isNotEmpty) ...[
        const ARDiagnosticsSectionHeading('AFFECTED ANCHORS'),
        Text(
          'Affected anchors',
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: JzSpacing.sm),
        Column(
          children: [
            for (final issue in cloudAnchorIssues.take(6))
              DiagnosticsIssueTile(
                issue: issue,
                onTap: anchorMemoryIds.contains(issue.memoryId)
                    ? () {
                        Navigator.pop(context);
                        onFocusMemory(issue.memoryId);
                      }
                    : null,
              ),
          ],
        ),
        if (cloudAnchorIssues.length > 6) ...[
          const SizedBox(height: JzSpacing.sm),
          Text(
            '+${cloudAnchorIssues.length - 6} more affected',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
      ],
    );
  }
}

/// Debug log controls and the copy / refresh actions.
class ARSceneActionsSection extends StatelessWidget {
  const ARSceneActionsSection({
    super.key,
    required this.diagnostics,
    required this.debugLog,
    required this.onCopyDebugLog,
    required this.onClearDebugLog,
    required this.onCopyBundle,
    required this.onCopyDiagnostics,
    required this.onRefresh,
  });

  final ARMemorySceneDiagnostics diagnostics;
  final ARDebugLog debugLog;
  final VoidCallback onCopyDebugLog;
  final VoidCallback onClearDebugLog;
  final VoidCallback onCopyBundle;
  final VoidCallback onCopyDiagnostics;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
      const ARDiagnosticsSectionHeading('DEBUG LOG'),
      ARDebugLogControls(
        log: debugLog,
        onCopy: onCopyDebugLog,
        onClear: onClearDebugLog,
      ),
      const ARDiagnosticsSectionHeading('ACTIONS & EXPORT'),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const ValueKey(
            'ar_scene_diagnostics_bundle_copy_button',
          ),
          onPressed: () => onCopyBundle(),
          icon: const Icon(Icons.inventory_2_outlined),
          label: const Text('Copy diagnostics bundle'),
        ),
      ),
      const SizedBox(height: JzSpacing.sm),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const ValueKey(
            'ar_scene_diagnostics_copy_button',
          ),
          onPressed: () => onCopyDiagnostics(),
          icon: const Icon(Icons.content_copy),
          label: const Text('Copy diagnostics'),
        ),
      ),
      const SizedBox(height: JzSpacing.sm),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          key: const ValueKey(
            'ar_scene_diagnostics_refresh_button',
          ),
          onPressed: () {
            Navigator.pop(context);
            onRefresh();
          },
          icon: const Icon(Icons.refresh),
          label: Text(diagnostics.refreshActionLabel),
        ),
      ),
      ],
    );
  }
}
