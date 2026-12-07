part of '../ar_viewer_screen.dart';

/// Copying diagnostics to the clipboard and managing the AR debug log.
extension _ARViewerDiagnosticsExport on _ARViewerScreenState {
  Future<void> _copySceneDiagnosticsBundle(
    ARMemorySceneDiagnostics diagnostics, {
    ARCaptureDiagnostics? latestCaptureDiagnostics,
  }) async {
    final bundle = ARSceneDiagnosticsExportBundle.fromDiagnostics(
      sceneDiagnostics: diagnostics,
      latestCaptureDiagnostics: latestCaptureDiagnostics,
    );
    await Clipboard.setData(
      ClipboardData(text: ARDiagnosticsExportPayloads.bundle(bundle)),
    );
    ref.read(arSceneDiagnosticsExportBundleCacheStoreProvider).saveBundle(
          bundle,
        );
    ref.invalidate(arSceneDiagnosticsExportBundleCacheProvider);
    if (!mounted) {
      return;
    }
    _showSnack(ARDiagnosticsExportPayloads.bundleCopiedMessage);
  }

  Future<void> _copySceneDiagnostics(
    ARMemorySceneDiagnostics diagnostics,
  ) {
    return _copyToClipboard(
      ARDiagnosticsExportPayloads.scene(diagnostics),
      ARDiagnosticsExportPayloads.sceneCopiedMessage,
    );
  }

  Future<void> _copyCaptureDiagnostics(ARCaptureDiagnostics diagnostics) {
    return _copyToClipboard(
      ARDiagnosticsExportPayloads.capture(diagnostics),
      ARDiagnosticsExportPayloads.captureCopiedMessage,
    );
  }

  Future<void> _copySessionDiagnosticsReport(ARDiagnosticsReport report) {
    return _copyToClipboard(
      ARDiagnosticsExportPayloads.sessionReport(report),
      ARDiagnosticsExportPayloads.sessionReportCopiedMessage,
    );
  }

  /// Copies the persisted debug log (survives a dropped debug connection).
  Future<void> _copyDebugLog() async {
    final text = await ref.read(arDebugLogProvider).export();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    _showSnack(ARDiagnosticsExportPayloads.debugLogCopiedMessage(text));
  }

  Future<void> _clearDebugLog() async {
    await ref.read(arDebugLogProvider).clear();
    if (!mounted) {
      return;
    }
    _showSnack(ARDiagnosticsExportPayloads.debugLogClearedMessage);
  }

  Future<void> _copyToClipboard(String payload, String confirmation) async {
    await Clipboard.setData(ClipboardData(text: payload));
    if (!mounted) {
      return;
    }
    _showSnack(confirmation);
  }

  /// Primary capture action: photograph the live AR view, or say why not.
  void _captureFromViewer(ARViewerCaptureState arCapture) {
    if (!arCapture.canCaptureSnapshot) {
      _showSnack(arCapture.snapshotUnavailableLabel);
      return;
    }
    unawaited(_captureARSnapshot());
  }

  /// Never publish a stand-in image: the frame must show the real photo.
  void _reportMissingSnapshot() {
    _logFrame('capture_snapshot failed: no camera frame');
    _showSnack('Could not read the camera view. Move slowly, try again.');
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
