import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_scene_diagnostics_sheet_data.dart';
import 'package:jejaku/features/ar_viewer/services/ar_debug_log.dart';
import 'package:jejaku/features/ar_viewer/services/ar_diagnostics_presentation.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_scene_diagnostics_sections.dart';
import 'package:material_ui/material_ui.dart';

/// What the diagnostics sheet can ask the viewer to do. The sheet owns no
/// side effects; the screen decides how to copy, clear, refresh and focus.
class ARSceneDiagnosticsActions {
  const ARSceneDiagnosticsActions({
    required this.onCopySessionReport,
    required this.onCopyCaptureDiagnostics,
    required this.onCopyBundle,
    required this.onCopyDiagnostics,
    required this.onCopyDebugLog,
    required this.onClearDebugLog,
    required this.onRefresh,
    required this.onFocusMemory,
  });

  final ValueChanged<ARDiagnosticsReport> onCopySessionReport;
  final ValueChanged<ARCaptureDiagnostics> onCopyCaptureDiagnostics;
  final VoidCallback onCopyBundle;
  final VoidCallback onCopyDiagnostics;
  final VoidCallback onCopyDebugLog;
  final VoidCallback onClearDebugLog;
  final VoidCallback onRefresh;
  final ValueChanged<String> onFocusMemory;
}

/// The content of the native scene diagnostics bottom sheet: a status chip and
/// the overview, runtime, assets, report, last-capture and affected-anchor
/// sections, then the debug log and the actions.
class ARSceneDiagnosticsSheet extends StatelessWidget {
  const ARSceneDiagnosticsSheet({
    super.key,
    required this.diagnostics,
    required this.anchors,
    required this.latestCaptureDiagnostics,
    required this.debugLog,
    required this.actions,
  });

  final ARMemorySceneDiagnostics diagnostics;
  final List<ARMemoryProjection> anchors;
  final ARCaptureDiagnostics? latestCaptureDiagnostics;
  final ARDebugLog debugLog;
  final ARSceneDiagnosticsActions actions;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final data = ARSceneDiagnosticsSheetData.of(
      diagnostics: diagnostics,
      anchors: anchors,
      latestCapture: latestCaptureDiagnostics,
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Native scene diagnostics',
                        style: TextStyle(
                          color: colors.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close diagnostics',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(
                    ARDiagnosticsPresentation.sceneIcon(diagnostics),
                    size: 16,
                  ),
                  label: Text(diagnostics.hudStatusLabel),
                  backgroundColor: ARDiagnosticsPresentation.sceneColor(
                    diagnostics,
                    colors,
                  ),
                ),
                ARSceneOverviewSection(diagnostics: diagnostics),
                ARSceneRuntimeSection(diagnostics: diagnostics),
                ARSceneAssetsSection(diagnostics: diagnostics),
                ARSceneSessionReportSection(
                  diagnostics: diagnostics,
                  data: data,
                  onCopy: actions.onCopySessionReport,
                ),
                ARSceneLastCaptureSection(
                  latestCaptureDiagnostics: latestCaptureDiagnostics,
                  data: data,
                  onCopy: actions.onCopyCaptureDiagnostics,
                ),
                ARSceneAffectedAnchorsSection(
                  data: data,
                  onFocusMemory: actions.onFocusMemory,
                ),
                ARSceneActionsSection(
                  diagnostics: diagnostics,
                  debugLog: debugLog,
                  onCopyDebugLog: actions.onCopyDebugLog,
                  onClearDebugLog: actions.onClearDebugLog,
                  onCopyBundle: actions.onCopyBundle,
                  onCopyDiagnostics: actions.onCopyDiagnostics,
                  onRefresh: actions.onRefresh,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
