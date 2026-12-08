import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_bottom_panel_sections.dart';

ARBottomPanelSections _sections({
  bool hasAnchors = true,
  bool isWallTrail = false,
  bool dashboard = true,
  bool troubleshooting = false,
  bool focused = false,
  int? journeySteps,
  bool capture = false,
}) {
  return ARBottomPanelSections.of(
    hasAnchors: hasAnchors,
    isWallTrail: isWallTrail,
    showInfoDashboard: dashboard,
    hasTroubleshooting: troubleshooting,
    hasFocusedAnchor: focused,
    journeyStepCount: journeySteps,
    showCaptureControls: capture,
  );
}

void main() {
  group('ARBottomPanelSections', () {
    test('plain dashboard shows only the pill row and action row', () {
      final s = _sections();
      expect(s.pillRow, isTrue);
      expect(s.actionRow, isTrue);
      expect(s.emptyHint, isFalse);
      expect(s.troubleshootingBanner, isFalse);
      expect(s.focusedPanel, isFalse);
      expect(s.journeyPanel, isFalse);
      expect(s.captureControls, isFalse);
    });

    test('everything on shows every section', () {
      final s = _sections(
        hasAnchors: false,
        troubleshooting: true,
        focused: true,
        journeySteps: 3,
        capture: true,
      );
      expect(s.emptyHint, isTrue);
      expect(s.troubleshootingBanner, isTrue);
      expect(s.focusedPanel, isTrue);
      expect(s.journeyPanel, isTrue);
      expect(s.pillRow, isTrue);
      expect(s.captureControls, isTrue);
      expect(s.actionRow, isTrue);
    });

    test('hiding the dashboard keeps the empty hint and the capture strip', () {
      final s = _sections(
        dashboard: false,
        hasAnchors: false,
        troubleshooting: true,
        focused: true,
        journeySteps: 3,
        capture: true,
      );
      expect(s.emptyHint, isTrue);
      expect(s.captureControls, isTrue);
      expect(s.troubleshootingBanner, isFalse);
      expect(s.focusedPanel, isFalse);
      expect(s.journeyPanel, isFalse);
      expect(s.pillRow, isFalse);
      expect(s.actionRow, isFalse);
    });

    test('empty hint is suppressed for a wall trail with no frames in range',
        () {
      expect(_sections(hasAnchors: false, isWallTrail: true).emptyHint, isFalse);
      expect(_sections(hasAnchors: false).emptyHint, isTrue);
      expect(_sections().emptyHint, isFalse);
    });

    test('journey panel needs more than one stop', () {
      expect(_sections().journeyPanel, isFalse);
      expect(_sections(journeySteps: 0).journeyPanel, isFalse);
      expect(_sections(journeySteps: 1).journeyPanel, isFalse);
      expect(_sections(journeySteps: 2).journeyPanel, isTrue);
    });

    test('troubleshooting banner needs a summary', () {
      expect(_sections().troubleshootingBanner, isFalse);
      expect(_sections(troubleshooting: true).troubleshootingBanner, isTrue);
    });
  });

  group('sourceWallStopCount', () {
    const stops = {'a': 1, 'c': 2};

    test('is null when the trail did not start from a wall', () {
      expect(
        ARBottomPanelSections.sourceWallStopCount(
          wallMemoryIds: null,
          trailStopNumbers: stops,
        ),
        isNull,
      );
    });

    test('counts only frames that are trail stops', () {
      expect(
        ARBottomPanelSections.sourceWallStopCount(
          wallMemoryIds: const ['a', 'b', 'c', 'd'],
          trailStopNumbers: stops,
        ),
        2,
      );
    });

    test('is zero for an empty wall', () {
      expect(
        ARBottomPanelSections.sourceWallStopCount(
          wallMemoryIds: const [],
          trailStopNumbers: stops,
        ),
        0,
      );
    });
  });
}
