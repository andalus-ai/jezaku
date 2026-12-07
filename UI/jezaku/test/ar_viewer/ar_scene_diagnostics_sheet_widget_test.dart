import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jejaku/features/ar_viewer/services/ar_debug_log.dart';
import 'package:jejaku/features/ar_viewer/services/ar_memory_scene_sync_service.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_scene_diagnostics_sheet.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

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

class _Calls {
  final focused = <String>[];
  final copiedCaptures = <ARCaptureDiagnostics>[];
  int bundle = 0;
  int diagnostics = 0;
  int debugLogCopy = 0;
  int debugLogClear = 0;
  int refresh = 0;

  ARSceneDiagnosticsActions get actions => ARSceneDiagnosticsActions(
        onCopySessionReport: (_) {},
        onCopyCaptureDiagnostics: copiedCaptures.add,
        onCopyBundle: () => bundle++,
        onCopyDiagnostics: () => diagnostics++,
        onCopyDebugLog: () => debugLogCopy++,
        onClearDebugLog: () => debugLogClear++,
        onRefresh: () => refresh++,
        onFocusMemory: focused.add,
      );
}

ARMemorySceneDiagnostics _healthy() => ARMemorySceneDiagnostics(
      lastSyncedAt: DateTime.utc(2026, 5, 28, 12),
      activeMemoryCount: 1,
    );

ARMemorySceneDiagnostics _withFailedAnchor() => ARMemorySceneDiagnostics(
      lastSyncedAt: DateTime.utc(2026, 5, 28, 12, 30),
      cloudAnchorsEnabled: true,
      activeMemoryCount: 1,
      cloudAnchorRecordMemoryIds: const {'a'},
      cloudAnchorResolutionFailureReasons: const {
        'a': ARMemoryCloudAnchorResolutionFailureReason.nativeError,
      },
    );

Future<void> _openSheet(
  WidgetTester tester, {
  required ARMemorySceneDiagnostics diagnostics,
  required _Calls calls,
  List<ARMemoryProjection>? anchors,
  ARCaptureDiagnostics? latestCapture,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final log = ARDebugLog(
    sink: InMemoryARDebugLogSink(),
    printer: (_) {},
    flushDelay: const Duration(days: 1),
  );
  addTearDown(log.dispose);

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => ARSceneDiagnosticsSheet(
                  diagnostics: diagnostics,
                  anchors: anchors ?? [_anchor()],
                  latestCaptureDiagnostics: latestCapture,
                  debugLog: log,
                  actions: calls.actions,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the title, status chip and the always-on sections',
      (tester) async {
    final diagnostics = _healthy();
    await _openSheet(tester, diagnostics: diagnostics, calls: _Calls());

    expect(find.text('Native scene diagnostics'), findsOneWidget);
    expect(find.widgetWithText(Chip, diagnostics.hudStatusLabel), findsOneWidget);
    for (final heading in const [
      'OVERVIEW',
      'RUNTIME & SYNCHRONIZATION',
      'ASSETS & CACHE',
      'DEBUG LOG',
      'ACTIONS & EXPORT',
    ]) {
      expect(find.text(heading), findsOneWidget, reason: heading);
    }
  });

  testWidgets('hides optional sections when there is nothing to show',
      (tester) async {
    await _openSheet(tester, diagnostics: _healthy(), calls: _Calls());

    expect(find.text('REPORTS & HISTORY'), findsNothing);
    expect(find.text('LAST CAPTURE'), findsNothing);
    expect(find.text('AFFECTED ANCHORS'), findsNothing);
  });

  testWidgets('close button dismisses the sheet', (tester) async {
    await _openSheet(tester, diagnostics: _healthy(), calls: _Calls());

    await tester.tap(find.byTooltip('Close diagnostics'));
    await tester.pumpAndSettle();

    expect(find.text('Native scene diagnostics'), findsNothing);
  });

  testWidgets('tapping an affected anchor closes the sheet and focuses it',
      (tester) async {
    final calls = _Calls();
    await _openSheet(
      tester,
      diagnostics: _withFailedAnchor(),
      calls: calls,
      anchors: [_anchor(id: 'a', title: 'Courtyard sketch')],
    );

    expect(find.text('AFFECTED ANCHORS'), findsOneWidget);
    expect(find.text('Courtyard sketch'), findsWidgets);

    await _tapKey(tester, 'ar_scene_diagnostics_issue_a');

    expect(calls.focused, ['a']);
    expect(find.text('Native scene diagnostics'), findsNothing);
  });

  testWidgets('an affected frame outside the scene cannot be focused',
      (tester) async {
    final calls = _Calls();
    await _openSheet(
      tester,
      diagnostics: _withFailedAnchor(),
      calls: calls,
      anchors: [_anchor(id: 'other')],
    );

    await _tapKey(tester, 'ar_scene_diagnostics_issue_a');

    expect(calls.focused, isEmpty);
    expect(find.text('Native scene diagnostics'), findsOneWidget);
  });

  testWidgets('last capture section copies the capture diagnostics',
      (tester) async {
    final calls = _Calls();
    final capture = ARCaptureDiagnostics(capturedAt: DateTime.utc(2026, 5, 28));
    await _openSheet(
      tester,
      diagnostics: _healthy(),
      calls: calls,
      latestCapture: capture,
    );

    expect(find.text('LAST CAPTURE'), findsOneWidget);

    await _tapKey(tester, 'ar_scene_diagnostics_capture_copy_button');

    expect(calls.copiedCaptures, [capture]);
    expect(find.text('Native scene diagnostics'), findsOneWidget);
  });

  testWidgets('export buttons forward to their actions and stay open',
      (tester) async {
    final calls = _Calls();
    await _openSheet(tester, diagnostics: _healthy(), calls: calls);

    await _tapKey(tester, 'ar_scene_diagnostics_bundle_copy_button');
    await _tapKey(tester, 'ar_scene_diagnostics_copy_button');
    await _tapKey(tester, 'ar_debug_log_copy_button');
    await _tapKey(tester, 'ar_debug_log_clear_button');

    expect(calls.bundle, 1);
    expect(calls.diagnostics, 1);
    expect(calls.debugLogCopy, 1);
    expect(calls.debugLogClear, 1);
    expect(find.text('Native scene diagnostics'), findsOneWidget);
  });

  testWidgets('refresh closes the sheet, then refreshes the scene',
      (tester) async {
    final diagnostics = _healthy();
    final calls = _Calls();
    await _openSheet(tester, diagnostics: diagnostics, calls: calls);

    await _tapKey(tester, 'ar_scene_diagnostics_refresh_button');

    expect(calls.refresh, 1);
    expect(find.text('Native scene diagnostics'), findsNothing);
  });
}
