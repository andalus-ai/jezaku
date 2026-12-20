part of '../ar_viewer_screen.dart';

/// The bottom action panel, kept out of the (very large) screen state.
extension _ARViewerBottomPanel on _ARViewerScreenState {
  Widget _buildBottomPanel(
    BuildContext context,
    List<ARMemoryProjection> anchors,
    int totalAnchors,
    ARMemoryProjection? focusedAnchor,
    List<ARWall> linkedWalls,
    AnchorJourneyStep? journeyStep,
    String? journeyTitle,
    ARWall? sourceWall,
    List<ARWall> extraWalls,
    Map<String, int> trailStopNumbers,
    AsyncValue<JejakuARCapabilities> arCapabilities,
    AsyncValue<JejakuARSessionPlan> arSessionPlan,
    ARViewerCaptureState arCapture,
    ARMemorySceneDiagnostics sceneDiagnostics,
    ARTrailProgress? trailProgress, {
    required bool showInfoDashboard,
    required bool showRecordingPanel,
  }) {
    final poseStatus = _poseStatus();
    final counts = ARHudCounts.of(
      anchors: anchors,
      totalAnchors: totalAnchors,
      trailStopNumbers: trailStopNumbers,
    );
    final isWallTrail = counts.isWallTrail;
    final missingTrailAnchor = _firstMissingTrailAnchor(
      trailProgress,
      _eligibleAnchors,
    );
    final sourceWallStopCount = ARBottomPanelSections.sourceWallStopCount(
      wallMemoryIds: sourceWall?.linkedMemoryIds,
      trailStopNumbers: trailStopNumbers,
    );

    final viewer = ref.watch(frameViewerContextProvider);
    final ownerActions = focusedAnchor == null
        ? null
        : FrameOwnerActions.of(focusedAnchor.memory, viewer);
    final showCaptureControls =
        showRecordingPanel || arCapture.recordingState != ARRecordingState.idle;
    final captureReadinessTrend = ARCaptureReadinessTrend.evaluate(
      sceneDiagnostics,
      arCapture,
    );
    final troubleshooting = ARTroubleshootingSummary.evaluate(sceneDiagnostics);
    final sections = ARBottomPanelSections.of(
      hasAnchors: anchors.isNotEmpty,
      isWallTrail: isWallTrail,
      showInfoDashboard: showInfoDashboard,
      hasTroubleshooting: troubleshooting != null,
      hasFocusedAnchor: focusedAnchor != null,
      journeyStepCount: journeyStep?.total,
      showCaptureControls: showCaptureControls,
      coachmarkPending: !ref.watch(arCoachmarkDismissedProvider),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (sections.coachmark) ...[
          ARCoachmarkCard(
            onDismiss: ref.read(arCoachmarkDismissedProvider.notifier).dismiss,
          ),
          const SizedBox(height: 8),
        ],
        if (sections.emptyHint) ...[
          FrameRadiusEmptyHint(
            radiusMeters: ref.watch(frameVisibilityPolicyProvider).enforcesRadius
                ? defaultFrameViewRadiusMeters
                : null,
            nearestOwnFrameMeters:
                _frameVisibility.nearestOwnFrameOutsideRadiusMeters,
          ),
          const SizedBox(height: 8),
        ],
        if (sections.troubleshootingBanner && troubleshooting != null) ...[
          ARTroubleshootingBanner(
            summary: troubleshooting,
            onTap: () => _showSceneDiagnosticsSheet(
              context,
              sceneDiagnostics,
              anchors,
              latestCaptureDiagnostics: ref
                  .read(captureSessionProvider.notifier)
                  .latestArDiagnostics,
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (sections.focusedPanel && focusedAnchor != null) ...[
          FocusedAnchorPanel(
            anchor: focusedAnchor,
            linkedWalls: linkedWalls,
            onOpenPhoto: () => Navigator.pushNamed(
              context,
              AppRoutes.memoryPhoto,
              arguments: focusedAnchor.memory.id,
            ),
            onChangeFrame: ownerActions!.canChangeFrame
                ? () => changeFrameStyle(context, ref, focusedAnchor.memory)
                : null,
            onDetails: ownerActions.canOpenDetails
                ? () => Navigator.pushNamed(
                      context,
                      AppRoutes.memoryDetails,
                      arguments: focusedAnchor.memory.id,
                    )
                : null,
            onCalibrate: ownerActions.canCalibrate
                ? () => Navigator.pushNamed(
                      context,
                      AppRoutes.memoryCalibration,
                      arguments: focusedAnchor.memory.id,
                    )
                : null,
            onOpenWall: (wall) => Navigator.pushNamed(
              context,
              AppRoutes.virtualWallDetails,
              arguments: wall.id,
            ),
            onRecenter: () => _recenterOnAnchor(focusedAnchor),
            onRehang: ownerActions.canRehang &&
                    _canOfferRehang(focusedAnchor.memory)
                ? () => _rehangMemory(focusedAnchor.memory)
                : null,
          ),
          const SizedBox(height: 12),
        ],
        if (sections.journeyPanel && journeyStep != null) ...[
          ARJourneyPanel(
            step: journeyStep,
            title: journeyTitle,
            trailProgress: trailProgress,
            headingDegrees: _headingDegrees,
            sourceWall: sourceWall,
            sourceWallStopCount: sourceWallStopCount,
            extraWalls: extraWalls,
            missingStopMemory: missingTrailAnchor?.memory,
            missingStopSpatialLabel: _missingStopSpatialLabel(
              missingTrailAnchor,
            ),
            onOpenSourceWall: sourceWall == null
                ? null
                : () => Navigator.pushNamed(
                      context,
                      AppRoutes.virtualWallDetails,
                      arguments: sourceWall.id,
                    ),
            onOpenExtraWall: (wall) => Navigator.pushNamed(
              context,
              AppRoutes.virtualWallDetails,
              arguments: wall.id,
            ),
            onPrevious: journeyStep.previousMemory == null
                ? null
                : () => _recenterOnMemoryId(
                      anchors,
                      journeyStep.previousMemory!.id,
                    ),
            onNext: journeyStep.nextMemory == null
                ? null
                : () => _recenterOnMemoryId(
                      anchors,
                      journeyStep.nextMemory!.id,
                    ),
            onOpenMissingStop: missingTrailAnchor == null
                ? null
                : (memoryId) => _recenterOnMemoryId(anchors, memoryId),
            onFinish: _finishTrail,
          ),
          const SizedBox(height: 12),
        ],
        if (sections.pillRow) ...[
          ARHudPillRow(
            poseStatus: poseStatus,
            headingDegrees: _headingDegrees,
            counts: counts,
            sceneDiagnostics: sceneDiagnostics,
            arSessionPlan: arSessionPlan,
            onOpenDiagnostics: () => _showSceneDiagnosticsSheet(
              context,
              sceneDiagnostics,
              anchors,
              latestCaptureDiagnostics: ref
                  .read(captureSessionProvider.notifier)
                  .latestArDiagnostics,
            ),
          ),
          if (sections.captureControls) const SizedBox(height: 12),
        ],
        if (sections.captureControls) ...[
          ARCaptureControls(
            state: arCapture,
            readinessTrend: captureReadinessTrend,
            onSnapshot: _captureARSnapshot,
            onRecord: _toggleARRecording,
            onPause: _pauseARRecording,
            onResume: _resumeARRecording,
            onCancel: _cancelARRecording,
          ),
        ],
        if (sections.actionRow) ...[
          const SizedBox(height: 16),
          ARBottomActionRow(
            isCaptureBusy: arCapture.isBusy,
            onList: () => showARAnchorSheet(
              context,
              anchors: const ARRoutePlanner().sheetAnchors(
                anchors,
                _journeyMemoryIds,
              ),
              focusedMemoryId: _focusedMemoryId,
              isWallTrail: _journeyMemoryIds.isNotEmpty,
              journeyTitle: _journeyTitle,
              onFocusAnchor: _recenterOnAnchor,
            ),
            onCapture: () => _captureFromViewer(arCapture),
          ),
        ],
      ],
    );
  }

  ARMemoryProjection? _firstMissingTrailAnchor(
    ARTrailProgress? progress,
    List<ARMemoryProjection> anchors,
  ) {
    return const ARRoutePlanner().firstMissingTrailAnchor(progress, anchors);
  }

  String? _missingStopSpatialLabel(ARMemoryProjection? anchor) {
    if (anchor == null) {
      return null;
    }
    return '${anchor.projection.distanceLabel} ${anchor.projection.directionLabel}';
  }
}
