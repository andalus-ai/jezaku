import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_capture_readiness_trend.dart';
import 'package:jejaku/features/ar_viewer/states/ar_capture_provider.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_capture_controls.dart';
import 'package:jezaku_ar/jezaku_ar.dart';
import 'package:material_ui/material_ui.dart';

const _capabilities = JejakuARCapabilities(
  engine: ARCapabilities(
    isARSupported: true,
    supportsWorldTracking: true,
    supportsSnapshotCapture: true,
    supportsRecordingEncode: true,
  ),
);

const _limited = ARSessionReadiness(
  level: ARSessionReadinessLevel.limited,
  label: 'Low light',
  detailLabel: 'Move to a brighter area.',
  canPlaceAnchors: false,
  canCaptureSnapshot: true,
  canRecord: true,
  primaryIssue: ARSessionHealthIssue.lowLight,
);

class _Presses {
  int snapshot = 0;
  int record = 0;
  int pause = 0;
  int resume = 0;
  int cancel = 0;
}

Widget _host(
  ARViewerCaptureState state,
  _Presses presses, {
  ARCaptureReadinessTrend? trend,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: ARCaptureControls(
          state: state,
          readinessTrend: trend,
          onSnapshot: () => presses.snapshot++,
          onRecord: () => presses.record++,
          onPause: () => presses.pause++,
          onResume: () => presses.resume++,
          onCancel: () => presses.cancel++,
        ),
      ),
    ),
  );
}

IconButton _button(WidgetTester tester, String key) {
  return tester.widget<IconButton>(
    find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(IconButton),
    ).first,
  );
}

void main() {
  testWidgets('waiting for a session disables every button', (tester) async {
    final presses = _Presses();
    const state = ARViewerCaptureState();
    await tester.pumpWidget(_host(state, presses));

    expect(find.text(state.statusLabel), findsOneWidget);
    expect(find.byIcon(Icons.sensors_off), findsOneWidget);
    for (final key in const [
      'ar_capture_snapshot_button',
      'ar_capture_record_button',
      'ar_capture_pause_button',
      'ar_capture_cancel_button',
    ]) {
      expect(_button(tester, key).onPressed, isNull, reason: key);
    }
  });

  testWidgets('an idle session can snapshot and start recording',
      (tester) async {
    final presses = _Presses();
    await tester.pumpWidget(
      _host(
        const ARViewerCaptureState(
          hasController: true,
          capabilities: _capabilities,
        ),
        presses,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('ar_capture_snapshot_button')));
    await tester.tap(find.byKey(const ValueKey('ar_capture_record_button')));

    expect(presses.snapshot, 1);
    expect(presses.record, 1);
    expect(_button(tester, 'ar_capture_pause_button').onPressed, isNull);
    expect(_button(tester, 'ar_capture_cancel_button').onPressed, isNull);
    expect(find.byTooltip('Start AR screen recording'), findsOneWidget);
  });

  testWidgets('a recording session offers pause, stop and discard',
      (tester) async {
    final presses = _Presses();
    await tester.pumpWidget(
      _host(
        const ARViewerCaptureState(
          hasController: true,
          capabilities: _capabilities,
          recordingState: ARRecordingState.recording,
          recordingElapsed: Duration(seconds: 5),
          recordingFrameCount: 50,
        ),
        presses,
      ),
    );

    expect(find.byTooltip('Stop AR screen recording'), findsOneWidget);
    expect(find.byTooltip('Pause AR screen recording'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('ar_capture_recording_progress_label')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('ar_capture_pause_button')));
    await tester.tap(find.byKey(const ValueKey('ar_capture_record_button')));
    await tester.tap(find.byKey(const ValueKey('ar_capture_cancel_button')));

    expect(presses.pause, 1);
    expect(presses.resume, 0);
    expect(presses.record, 1);
    expect(presses.cancel, 1);
  });

  testWidgets('a paused session resumes instead of pausing', (tester) async {
    final presses = _Presses();
    await tester.pumpWidget(
      _host(
        const ARViewerCaptureState(
          hasController: true,
          capabilities: _capabilities,
          recordingState: ARRecordingState.paused,
        ),
        presses,
      ),
    );

    expect(find.byTooltip('Resume AR screen recording'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ar_capture_pause_button')));

    expect(presses.resume, 1);
    expect(presses.pause, 0);
  });

  testWidgets('a low live frame rate is called out while recording',
      (tester) async {
    await tester.pumpWidget(
      _host(
        const ARViewerCaptureState(
          hasController: true,
          capabilities: _capabilities,
          recordingState: ARRecordingState.recording,
          recordingElapsed: Duration(seconds: 10),
          recordingFrameCount: 100,
          recordingTargetFps: 30,
        ),
        _Presses(),
      ),
    );

    expect(
      find.byKey(const ValueKey('ar_capture_recording_quality_warning_label')),
      findsOneWidget,
    );
    expect(find.textContaining('Low live FPS'), findsOneWidget);
  });

  testWidgets('readiness guidance and the trend hint are shown',
      (tester) async {
    const state = ARViewerCaptureState(
      hasController: true,
      capabilities: _capabilities,
      readiness: _limited,
    );
    await tester.pumpWidget(
      _host(
        state,
        _Presses(),
        trend: const ARCaptureReadinessTrend(
          label: 'AR improving: Ready',
          color: Colors.green,
        ),
      ),
    );

    expect(
      find.byKey(const ValueKey('ar_capture_readiness_detail_label')),
      findsOneWidget,
    );
    expect(find.text('AR improving: Ready'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
  });

  testWidgets('an error is the status line and the icon tooltip',
      (tester) async {
    await tester.pumpWidget(
      _host(
        const ARViewerCaptureState(errorMessage: 'Recorder crashed'),
        _Presses(),
      ),
    );

    expect(find.text('Capture issue'), findsOneWidget);
    expect(find.byTooltip('Recorder crashed'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });
}
