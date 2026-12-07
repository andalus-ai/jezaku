import 'dart:convert';

import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/models/ar_scene_diagnostics_export_bundle.dart';

/// What gets copied to the clipboard when someone exports AR diagnostics, and
/// the confirmation they see. Pure so the exact payloads are unit-tested; the
/// screen only does the clipboard write and the snack bar.
abstract final class ARDiagnosticsExportPayloads {
  static const bundleCopiedMessage = 'AR diagnostics bundle copied';
  static const sceneCopiedMessage = 'AR diagnostics copied';
  static const captureCopiedMessage = 'AR capture diagnostics copied';
  static const sessionReportCopiedMessage = 'AR session report copied';
  static const debugLogClearedMessage = 'Debug log cleared';
  static const debugLogEmptyMessage =
      'Debug log is empty. Turn it on and reproduce the problem.';

  /// Pretty-printed JSON, so a pasted report stays readable.
  static String encode(Map<String, Object?> map) {
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static String bundle(ARSceneDiagnosticsExportBundle bundle) =>
      encode(bundle.toMap());

  static String scene(ARMemorySceneDiagnostics diagnostics) =>
      encode(diagnostics.toMap());

  /// Only the syncable subset when there is one, otherwise everything the
  /// capture recorded locally.
  static String capture(ARCaptureDiagnostics diagnostics) =>
      encode(diagnostics.toSyncableMap() ?? diagnostics.toMap());

  static String sessionReport(ARDiagnosticsReport report) =>
      encode(report.toSyncableMap());

  /// Confirmation for a debug-log copy: how many lines, or how to fill an
  /// empty log.
  static String debugLogCopiedMessage(String exportedText) {
    if (exportedText.isEmpty) {
      return debugLogEmptyMessage;
    }
    return 'Debug log copied (${exportedText.split('\n').length} lines)';
  }
}
