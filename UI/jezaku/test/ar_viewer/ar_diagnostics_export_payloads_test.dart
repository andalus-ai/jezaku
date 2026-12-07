import 'dart:convert';

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/models/ar_scene_diagnostics_export_bundle.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_diagnostics_export_payloads.dart';

Object? _roundTrip(Map<String, Object?> map) => jsonDecode(jsonEncode(map));

void main() {
  final scene = ARMemorySceneDiagnostics(
    lastSyncedAt: DateTime.utc(2026, 5, 28, 12),
    activeMemoryCount: 2,
  );
  final capture = ARCaptureDiagnostics(capturedAt: DateTime.utc(2026, 5, 28));

  group('encode', () {
    test('pretty prints with two-space indentation', () {
      expect(
        ARDiagnosticsExportPayloads.encode(const {'a': 1}),
        '{\n  "a": 1\n}',
      );
    });
  });

  group('payloads', () {
    test('scene is the scene diagnostics map as JSON', () {
      final payload = ARDiagnosticsExportPayloads.scene(scene);

      expect(jsonDecode(payload), _roundTrip(scene.toMap()));
      expect(payload, contains('\n  "'));
    });

    test('bundle is the export bundle map as JSON', () {
      final bundle = ARSceneDiagnosticsExportBundle.fromDiagnostics(
        sceneDiagnostics: scene,
        latestCaptureDiagnostics: capture,
      );

      expect(
        jsonDecode(ARDiagnosticsExportPayloads.bundle(bundle)),
        _roundTrip(bundle.toMap()),
      );
    });

    test('capture prefers the syncable map and falls back to the full map', () {
      final expected = capture.toSyncableMap() ?? capture.toMap();

      expect(
        jsonDecode(ARDiagnosticsExportPayloads.capture(capture)),
        _roundTrip(expected),
      );
    });

    test('session report exports only the syncable view', () {
      final report = ARDiagnosticsReport.fromTimeline(
        ARDiagnosticsTimeline(),
        generatedAt: DateTime.utc(2026, 5, 28),
      );

      expect(
        jsonDecode(ARDiagnosticsExportPayloads.sessionReport(report)),
        _roundTrip(report.toSyncableMap()),
      );
    });
  });

  group('debugLogCopiedMessage', () {
    test('tells the user how to fill an empty log', () {
      expect(
        ARDiagnosticsExportPayloads.debugLogCopiedMessage(''),
        ARDiagnosticsExportPayloads.debugLogEmptyMessage,
      );
      expect(
        ARDiagnosticsExportPayloads.debugLogEmptyMessage,
        contains('reproduce the problem'),
      );
    });

    test('reports the number of lines copied', () {
      expect(
        ARDiagnosticsExportPayloads.debugLogCopiedMessage('a\nb\nc'),
        'Debug log copied (3 lines)',
      );
    });
  });

  test('confirmation messages keep their user-facing wording', () {
    expect(
      ARDiagnosticsExportPayloads.bundleCopiedMessage,
      'AR diagnostics bundle copied',
    );
    expect(
      ARDiagnosticsExportPayloads.sceneCopiedMessage,
      'AR diagnostics copied',
    );
    expect(
      ARDiagnosticsExportPayloads.captureCopiedMessage,
      'AR capture diagnostics copied',
    );
    expect(
      ARDiagnosticsExportPayloads.sessionReportCopiedMessage,
      'AR session report copied',
    );
    expect(
      ARDiagnosticsExportPayloads.debugLogClearedMessage,
      'Debug log cleared',
    );
  });
}
