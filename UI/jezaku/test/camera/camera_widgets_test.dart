import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/models/imported_capture_candidate.dart';
import 'package:jejaku/features/camera/presentation/camera_presentation.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/camera/widgets/anchor_setup_sheet.dart';
import 'package:jejaku/features/camera/widgets/camera_bottom_controls.dart';
import 'package:jejaku/features/camera/widgets/camera_preview_fallback.dart';
import 'package:jejaku/features/camera/widgets/camera_settings_sheet.dart';
import 'package:jejaku/features/camera/widgets/camera_top_controls.dart';
import 'package:jejaku/features/camera/widgets/import_picker_sheet.dart';

const _snapshot = CaptureSensorSnapshot(
  latitude: -6.9175,
  longitude: 107.6191,
  altitudeMeters: 714.2,
  headingDegrees: 90,
  pitchDegrees: -2,
  rollDegrees: 0.4,
  gpsAccuracyMeters: 3.2,
  anchorType: 'Hybrid geo/orientation',
  captureSource: 'GPS + compass + gyro',
);

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MaterialApp(home: Scaffold(body: Center(child: child))),
  );
}

/// Opens [open] from a button, with a tall surface so sheets are not clipped.
Future<void> _pumpSheetHost(
  WidgetTester tester, {
  required Future<void> Function(BuildContext context) open,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => open(context),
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

void main() {
  group('CameraTopControls', () {
    Future<void> pumpControls(
      WidgetTester tester,
      CameraCockpitState cockpit, {
      List<String>? taps,
    }) {
      void record(String name) => taps?.add(name);
      return _pump(
        tester,
        CameraTopControls(
          cockpit: cockpit,
          onClose: () => record('close'),
          onToggleCockpit: () => record('cockpit'),
          onToggleGrid: () => record('grid'),
          onToggleLevel: () => record('level'),
          onOpenSettings: () => record('settings'),
        ),
      );
    }

    testWidgets('a closed cockpit offers only close and show navigation',
        (tester) async {
      final taps = <String>[];
      await pumpControls(tester, const CameraCockpitState(), taps: taps);

      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.byTooltip('Show navigation'), findsOneWidget);
      expect(find.byTooltip('Toggle grid'), findsNothing);
      expect(find.byTooltip('Camera settings'), findsNothing);

      await tester.tap(find.byTooltip('Show navigation'));
      await tester.tap(find.byTooltip('Close'));
      expect(taps, ['cockpit', 'close']);
    });

    testWidgets('an open cockpit adds the assists and settings',
        (tester) async {
      final taps = <String>[];
      await pumpControls(
        tester,
        const CameraCockpitState(isVisible: true),
        taps: taps,
      );

      expect(find.byTooltip('Hide navigation'), findsOneWidget);

      await tester.tap(find.byTooltip('Toggle grid'));
      await tester.tap(find.byTooltip('Toggle level'));
      await tester.tap(find.byTooltip('Camera settings'));
      expect(taps, ['grid', 'level', 'settings']);
    });
  });

  group('CameraBottomControls', () {
    Future<void> pumpControls(
      WidgetTester tester, {
      bool showCockpit = false,
      bool isCapturing = false,
      bool isCaptured = false,
      List<String>? taps,
      ValueChanged<double>? onExposureChanged,
    }) {
      void record(String name) => taps?.add(name);
      return _pump(
        tester,
        SizedBox(
          width: 360,
          child: CameraBottomControls(
            showCockpit: showCockpit,
            exposure: 0.5,
            anchorPlanLabel: 'Standard - 30 m',
            isCapturing: isCapturing,
            isCaptured: isCaptured,
            onExposureChanged: onExposureChanged ?? (_) {},
            onCapture: () => record('capture'),
            onImport: () => record('import'),
            onAnchorSetup: () => record('anchor'),
          ),
        ),
      );
    }

    testWidgets('shows the shutter row and routes its actions',
        (tester) async {
      final taps = <String>[];
      await pumpControls(tester, taps: taps);

      expect(find.byType(Slider), findsNothing);
      expect(find.textContaining('Anchor: '), findsNothing);

      await tester.tap(find.text('Import'));
      await tester.tap(find.byTooltip('Capture memory'));
      await tester.tap(find.text('Anchor'));
      expect(taps, ['import', 'capture', 'anchor']);
    });

    testWidgets('the cockpit adds exposure and the anchor plan',
        (tester) async {
      final taps = <String>[];
      double? exposure;
      await pumpControls(
        tester,
        showCockpit: true,
        taps: taps,
        onExposureChanged: (value) => exposure = value,
      );

      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('0.5'), findsOneWidget);
      expect(find.text('Anchor: Standard - 30 m'), findsOneWidget);

      await tester.tap(find.text('Anchor: Standard - 30 m'));
      expect(taps, ['anchor']);

      await tester.drag(find.byType(Slider), const Offset(60, 0));
      expect(exposure, isNotNull);
    });

    testWidgets('the shutter is disabled while a capture is prepared',
        (tester) async {
      final taps = <String>[];
      await pumpControls(tester, isCapturing: true, taps: taps);

      expect(find.byIcon(Icons.hourglass_top), findsOneWidget);
      await tester.tap(find.byTooltip('Capture memory'));
      expect(taps, isEmpty);
    });

    testWidgets('shows a tick once a capture was staged', (tester) async {
      await pumpControls(tester, isCaptured: true);

      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(find.byIcon(Icons.camera_alt), findsNothing);
    });
  });

  group('CameraPreviewFallback', () {
    testWidgets('explains what is happening and offers the action',
        (tester) async {
      var taps = 0;
      await _pump(
        tester,
        CameraPreviewFallback(
          isCaptured: false,
          message: 'Camera unavailable.',
          actionLabel: 'Try again',
          onAction: () => taps++,
        ),
      );

      expect(find.text('AR Camera Preview'), findsOneWidget);
      expect(find.text('Camera unavailable.'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      expect(taps, 1);
    });

    testWidgets('without a message or action it is only the placeholder',
        (tester) async {
      await _pump(tester, const CameraPreviewFallback(isCaptured: false));

      expect(find.text('AR Camera Preview'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('shows the success tick after a capture', (tester) async {
      await _pump(
        tester,
        const CameraPreviewFallback(isCaptured: true, message: 'ignored'),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text('AR Camera Preview'), findsNothing);
      expect(find.text('ignored'), findsNothing);
    });
  });

  group('camera settings sheet', () {
    testWidgets('a switch closes the sheet and reports the new state',
        (tester) async {
      CameraCockpitState? changed;
      await _pumpSheetHost(
        tester,
        open: (context) => showCameraSettingsSheet(
          context,
          current: const CameraCockpitState(isVisible: true),
          onChanged: (next) => changed = next,
        ),
      );

      final cockpitSwitch = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Cockpit navigation'),
      );
      expect(cockpitSwitch.value, isTrue);

      await tester.tap(find.text('Grid'));
      await tester.pumpAndSettle();

      expect(changed?.isGridVisible, isTrue);
      expect(changed?.isVisible, isTrue);
      expect(find.text('Level assist'), findsNothing);
    });

    testWidgets('turning the cockpit off keeps the other assists',
        (tester) async {
      CameraCockpitState? changed;
      await _pumpSheetHost(
        tester,
        open: (context) => showCameraSettingsSheet(
          context,
          current: const CameraCockpitState(
            isVisible: true,
            isLevelVisible: true,
          ),
          onChanged: (next) => changed = next,
        ),
      );

      await tester.tap(find.text('Cockpit navigation'));
      await tester.pumpAndSettle();

      expect(changed?.isVisible, isFalse);
      expect(changed?.isLevelVisible, isTrue);
    });
  });

  group('anchor setup sheet', () {
    testWidgets('starts on the current preset and returns the one chosen',
        (tester) async {
      CaptureAnchorPreset? chosen;
      await _pumpSheetHost(
        tester,
        open: (context) async {
          chosen = await showAnchorSetupSheet(
            context,
            initial: CaptureAnchorPreset.standard,
          );
        },
      );

      final standard = tester.widget<ListTile>(
        find.byKey(const ValueKey('anchor_preset_standard')),
      );
      expect(standard.selected, isTrue);

      await tester.tap(find.byKey(const ValueKey('anchor_preset_area')));
      await tester.pump();
      final area = tester.widget<ListTile>(
        find.byKey(const ValueKey('anchor_preset_area')),
      );
      expect(area.selected, isTrue);

      await tester.tap(find.byKey(const ValueKey('use_anchor_preset_button')));
      await tester.pumpAndSettle();

      expect(chosen, CaptureAnchorPreset.area);
    });

    testWidgets('dismissing the sheet chooses nothing', (tester) async {
      CaptureAnchorPreset? chosen = CaptureAnchorPreset.tight;
      await _pumpSheetHost(
        tester,
        open: (context) async {
          chosen = await showAnchorSetupSheet(
            context,
            initial: CaptureAnchorPreset.standard,
          );
        },
      );

      await tester.tapAt(const Offset(400, 20));
      await tester.pumpAndSettle();

      expect(chosen, isNull);
    });
  });

  group('import picker sheet', () {
    final candidates = [
      ImportedCaptureCandidate(
        title: 'Cafe terrace',
        description: 'Taken last weekend.',
        capturedAt: DateTime.utc(2026, 11, 28),
        snapshot: _snapshot,
      ),
      ImportedCaptureCandidate(
        title: 'Old library',
        description: 'Taken in March.',
        capturedAt: DateTime.utc(2026, 3, 2),
        snapshot: _snapshot,
      ),
    ];

    testWidgets('lists the photos with their location and accuracy',
        (tester) async {
      await _pumpSheetHost(
        tester,
        open: (context) => showImportPickerSheet(
          context,
          candidates: candidates,
        ),
      );

      expect(find.text('Import Photo'), findsOneWidget);
      expect(find.text('Cafe terrace'), findsOneWidget);
      expect(find.text('Old library'), findsOneWidget);
      expect(
        find.textContaining(candidates.first.metadataSummary),
        findsNWidgets(2),
      );
    });

    testWidgets('returns the photo that was tapped', (tester) async {
      ImportedCaptureCandidate? chosen;
      await _pumpSheetHost(
        tester,
        open: (context) async {
          chosen = await showImportPickerSheet(
            context,
            candidates: candidates,
          );
        },
      );

      await tester.tap(find.text('Old library'));
      await tester.pumpAndSettle();

      expect(chosen, same(candidates.last));
    });

    testWidgets('dismissing returns null', (tester) async {
      ImportedCaptureCandidate? chosen = candidates.first;
      await _pumpSheetHost(
        tester,
        open: (context) async {
          chosen = await showImportPickerSheet(
            context,
            candidates: candidates,
          );
        },
      );

      await tester.tapAt(const Offset(400, 20));
      await tester.pumpAndSettle();

      expect(chosen, isNull);
    });
  });
}
