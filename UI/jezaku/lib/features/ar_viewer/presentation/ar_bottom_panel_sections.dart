/// Which sections the AR viewer's bottom panel shows, top to bottom.
///
/// Pure so the rules can be tested without building the panel:
///
/// - the "no frames in range" hint is a first-class empty state and is not
///   gated by the info dashboard, so it stays visible with the rest hidden;
/// - the troubleshooting banner, focused-frame panel, journey panel, pill row
///   and action row all belong to the info dashboard;
/// - a journey panel is only worth showing for a journey of more than one
///   stop;
/// - the capture strip is independent of the dashboard, so a running
///   recording can always be stopped.
class ARBottomPanelSections {
  const ARBottomPanelSections({
    required this.emptyHint,
    required this.troubleshootingBanner,
    required this.focusedPanel,
    required this.journeyPanel,
    required this.pillRow,
    required this.captureControls,
    required this.actionRow,
    this.coachmark = false,
  });

  factory ARBottomPanelSections.of({
    required bool hasAnchors,
    required bool isWallTrail,
    required bool showInfoDashboard,
    required bool hasTroubleshooting,
    required bool hasFocusedAnchor,
    required int? journeyStepCount,
    required bool showCaptureControls,
    bool coachmarkPending = false,
  }) {
    final journeyPanel =
        showInfoDashboard && journeyStepCount != null && journeyStepCount > 1;
    return ARBottomPanelSections(
      // Getting-started tips yield to anything that needs attention: a
      // missing-frames hint, a tracking problem, a focused frame or a journey.
      coachmark: coachmarkPending &&
          showInfoDashboard &&
          hasAnchors &&
          !hasTroubleshooting &&
          !hasFocusedAnchor &&
          !journeyPanel,
      emptyHint: !hasAnchors && !isWallTrail,
      troubleshootingBanner: showInfoDashboard && hasTroubleshooting,
      focusedPanel: showInfoDashboard && hasFocusedAnchor,
      journeyPanel: journeyPanel,
      pillRow: showInfoDashboard,
      captureControls: showCaptureControls,
      actionRow: showInfoDashboard,
    );
  }

  /// The dismissible getting-started card.
  final bool coachmark;

  /// Explains why no frame is on screen (radius, nearest own frame).
  final bool emptyHint;

  /// Tappable summary of what is wrong with the AR scene.
  final bool troubleshootingBanner;

  /// Details and actions for the frame the viewer is aiming at.
  final bool focusedPanel;

  /// Progress through a multi-stop journey or trail.
  final bool journeyPanel;

  /// Pose, heading and count chips.
  final bool pillRow;

  /// Snapshot and recording controls.
  final bool captureControls;

  /// List and capture buttons.
  final bool actionRow;

  /// How many of a wall's frames are stops of the current trail, or `null`
  /// when the trail did not start from a wall.
  static int? sourceWallStopCount({
    required Iterable<String>? wallMemoryIds,
    required Map<String, int> trailStopNumbers,
  }) {
    return wallMemoryIds
        ?.where((memoryId) => trailStopNumbers.containsKey(memoryId))
        .length;
  }
}
