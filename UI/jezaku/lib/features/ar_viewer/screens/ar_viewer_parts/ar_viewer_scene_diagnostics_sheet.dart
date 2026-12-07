part of '../ar_viewer_screen.dart';

/// Opens the scene diagnostics bottom sheet and wires its actions to the
/// screen. The sheet itself lives in `widgets/ar_scene_diagnostics_sheet.dart`.
extension _ARViewerSceneDiagnosticsSheet on _ARViewerScreenState {
  void _showSceneDiagnosticsSheet(
    BuildContext context,
    ARMemorySceneDiagnostics diagnostics,
    List<ARMemoryProjection> anchors, {
    ARCaptureDiagnostics? latestCaptureDiagnostics,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => ARSceneDiagnosticsSheet(
        diagnostics: diagnostics,
        anchors: anchors,
        latestCaptureDiagnostics: latestCaptureDiagnostics,
        debugLog: ref.read(arDebugLogProvider),
        actions: ARSceneDiagnosticsActions(
          onCopySessionReport: _copySessionDiagnosticsReport,
          onCopyCaptureDiagnostics: _copyCaptureDiagnostics,
          onCopyBundle: () => _copySceneDiagnosticsBundle(
            diagnostics,
            latestCaptureDiagnostics: latestCaptureDiagnostics,
          ),
          onCopyDiagnostics: () => _copySceneDiagnostics(diagnostics),
          onCopyDebugLog: _copyDebugLog,
          onClearDebugLog: _clearDebugLog,
          onRefresh: _refreshNativeScene,
          onFocusMemory: (memoryId) => _recenterOnMemoryId(anchors, memoryId),
        ),
      ),
    );
  }
}
