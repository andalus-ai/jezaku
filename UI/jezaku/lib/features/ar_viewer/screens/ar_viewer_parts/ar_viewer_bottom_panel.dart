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
    final colors = Theme.of(context).colorScheme;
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
    final sourceWallStopCount = sourceWall?.linkedMemoryIds
        .where((memoryId) => trailStopNumbers.containsKey(memoryId))
        .length;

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

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (anchors.isEmpty && !isWallTrail) ...[
          FrameRadiusEmptyHint(
            radiusMeters: ref.watch(frameVisibilityPolicyProvider).enforcesRadius
                ? defaultFrameViewRadiusMeters
                : null,
            nearestOwnFrameMeters:
                _frameVisibility.nearestOwnFrameOutsideRadiusMeters,
          ),
          const SizedBox(height: 8),
        ],
        if (showInfoDashboard && troubleshooting != null) ...[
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
        if (showInfoDashboard && focusedAnchor != null) ...[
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
        if (showInfoDashboard &&
            journeyStep != null &&
            journeyStep.total > 1) ...[
          _ARJourneyPanel(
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
        if (showInfoDashboard) ...[
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              HudPill(
                key: const ValueKey('ar_pose_source_hud'),
                icon: poseStatus.icon,
                label:
                    '${_headingDegrees.round()} deg · ${poseStatus.shortLabel}',
                color: poseStatus.color(colors),
                tooltip: poseStatus.sourceDetail,
              ),
              HudPill(
                icon: Icons.photo_camera,
                label: counts.inViewLabel,
                color: colors.primary,
              ),
              HudPill(
                icon: Icons.verified,
                label: counts.reliableLabel,
                color: colors.tertiary,
              ),
              if (sceneDiagnostics.hasSessionHealth)
                HudPill(
                  key: const ValueKey('ar_session_health_hud'),
                  icon: ARDiagnosticsPresentation.sessionHealthIcon(sceneDiagnostics),
                  label: sceneDiagnostics.sessionHealthHudLabel,
                  color: ARDiagnosticsPresentation.sessionHealthColor(sceneDiagnostics, colors),
                  tooltip: sceneDiagnostics.sessionHealthDetailLabel,
                ),
              if (counts.review > 0)
                HudPill(
                  icon: Icons.warning_amber,
                  label: counts.reviewLabel,
                  color: Colors.redAccent.shade100,
                ),
              HudPill(
                key: const ValueKey('ar_scene_diagnostics_hud'),
                icon: ARDiagnosticsPresentation.sceneIcon(sceneDiagnostics),
                label: sceneDiagnostics.hudStatusLabel,
                color: ARDiagnosticsPresentation.sceneColor(sceneDiagnostics, colors),
                tooltip: sceneDiagnostics.detailStatusLabel,
                onTap: () => _showSceneDiagnosticsSheet(
                  context,
                  sceneDiagnostics,
                  anchors,
                  latestCaptureDiagnostics: ref
                      .read(captureSessionProvider.notifier)
                      .latestArDiagnostics,
                ),
              ),
              ..._capabilityHudPills(arSessionPlan, sceneDiagnostics, colors),
            ],
          ),
          if (showCaptureControls) const SizedBox(height: 12),
        ],
        if (showCaptureControls) ...[
          _ARCaptureControls(
            state: arCapture,
            readinessTrend: captureReadinessTrend,
            onSnapshot: _captureARSnapshot,
            onRecord: _toggleARRecording,
            onPause: _pauseARRecording,
            onResume: _resumeARRecording,
            onCancel: _cancelARRecording,
          ),
        ],
        if (showInfoDashboard) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showARAnchorSheet(
                    context,
                    anchors: _sheetAnchors(anchors),
                    focusedMemoryId: _focusedMemoryId,
                    isWallTrail: _journeyMemoryIds.isNotEmpty,
                    journeyTitle: _journeyTitle,
                    onFocusAnchor: _recenterOnAnchor,
                  ),
                  icon: const Icon(Icons.list),
                  label: const Text('List'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('ar_viewer_capture_button'),
                  // Photograph through the running AR session. The separate
                  // camera screen competes with ARCore for the camera, which
                  // leaves AR stale and saves a generated placeholder.
                  onPressed: arCapture.isBusy
                      ? null
                      : () => _captureFromViewer(arCapture),
                  icon: const Icon(Icons.add_a_photo),
                  label: const Text('Capture'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> _capabilityHudPills(
    AsyncValue<JejakuARSessionPlan> arSessionPlan,
    ARMemorySceneDiagnostics sceneDiagnostics,
    ColorScheme colors,
  ) {
    return [
      for (final pill in ARCapabilityPills.forPlan(
        arSessionPlan,
        sceneDiagnostics,
        colors,
      ))
        HudPill(
          icon: pill.icon,
          label: pill.label,
          color: pill.color,
          tooltip: pill.tooltip,
        ),
    ];
  }
}
