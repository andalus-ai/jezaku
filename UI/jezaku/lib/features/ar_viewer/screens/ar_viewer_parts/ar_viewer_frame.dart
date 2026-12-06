part of '../ar_viewer_screen.dart';

/// Derives one build's [ARViewerFrame] from providers and state, and builds
/// the overlay widgets from it. Both need the screen state (`ref`, HUD, AR
/// controller), so they stay with the screen.
extension _ARViewerFrameDeriver on _ARViewerScreenState {
  /// Watches the providers and projects, filters and focuses the anchors.
  /// Must be called from [build] because it uses `ref.watch`.
  ARViewerFrame _deriveFrame() {
    final anchors = ref.watch(viewerAnchorsProvider);
    final captureSession = ref.watch(captureSessionProvider);
    final viewerOrigin = _viewerOriginFor(captureSession.previewSnapshot);
    final arCapabilities = ref.watch(arViewerCapabilitiesProvider);
    final arSessionPlan = ref.watch(arViewerSessionPlanProvider);
    final sceneDiagnostics = _sceneDiagnosticsForSession(
      ref.watch(arMemorySceneDiagnosticsProvider),
    );
    final arCapture = ref.watch(arViewerCaptureProvider);
    final trailProgress = ref.watch(activeARTrailProgressProvider);
    final viewerPose = JejakuViewerPose(
      origin: viewerOrigin,
      headingDegrees: _headingDegrees,
      pitchDegrees: -2,
      horizontalFovDegrees: 118,
      verticalFovDegrees: 52,
      maxDistanceMeters: 260,
    );
    final projectionStopwatch = kDebugMode ? (Stopwatch()..start()) : null;
    final projectedAnchors = projectAnchorMemories(
      memories: anchors,
      viewerPose: viewerPose,
      onlyInRange: false,
      cache: _memoryProjectionCache,
    );
    projectionStopwatch?.stop();
    _lastProjectionBuildDuration =
        Duration(microseconds: projectionStopwatch?.elapsedMicroseconds ?? 0);
    const routePlanner = ARRoutePlanner();
    final trailStopNumbers = routePlanner.trailStopNumbers(_journeyMemoryIds);
    final viewable = _applyFrameVisibility(projectedAnchors);
    final activeProjectedAnchors =
        _activeProjectedAnchors(viewable, trailStopNumbers);
    final focusedAnchor = _focusedAnchor(activeProjectedAnchors);
    final linkedWalls = focusedAnchor == null
        ? const <ARWall>[]
        : ref.watch(memoryLinkedWallsProvider(focusedAnchor.memory.id));
    final journeySteps = _journeyMemoryIds.isEmpty
        ? ref.watch(spatialJourneyProvider)
        : _customJourneySteps(anchors, viewerOrigin);
    final journeyStep = focusedAnchor == null
        ? null
        : routePlanner.journeyStepFor(journeySteps, focusedAnchor.memory.id);
    final walls = ref.watch(arWallsProvider);
    final wallTitles = wallTitlesByMemoryId(walls);
    final route = routePlanner.resolveWalls(
      walls,
      routeMemoryIds: _journeyMemoryIds,
      sourceWallId: _sourceWallId,
      trailSession: _trailSession,
    );

    return ARViewerFrame(
      anchors: anchors,
      viewerOrigin: viewerOrigin,
      arCapabilities: arCapabilities,
      arSessionPlan: arSessionPlan,
      arCapture: arCapture,
      sceneDiagnostics: sceneDiagnostics,
      trailProgress: trailProgress,
      trailStopNumbers: trailStopNumbers,
      viewable: viewable,
      activeProjectedAnchors: activeProjectedAnchors,
      focusedAnchor: focusedAnchor,
      linkedWalls: linkedWalls,
      journeyStep: journeyStep,
      wallTitlesByMemoryId: wallTitles,
      sourceWall: route.sourceWall,
      extraWalls: route.extraWalls,
    );
  }

  /// The HUD, anchor cards and panels drawn over the camera, bottom-most
  /// first. Lives inside the recording boundary so captures include it.
  List<Widget> _buildOverlayChildren(
    BuildContext context,
    ARViewerFrame frame,
  ) {
    final anchors = frame.anchors;
    final arCapabilities = frame.arCapabilities;
    final arSessionPlan = frame.arSessionPlan;
    final arCapture = frame.arCapture;
    final sceneDiagnostics = frame.sceneDiagnostics;
    final trailProgress = frame.trailProgress;
    final trailStopNumbers = frame.trailStopNumbers;
    final viewable = frame.viewable;
    final activeProjectedAnchors = frame.activeProjectedAnchors;
    final focusedAnchor = frame.focusedAnchor;
    final linkedWalls = frame.linkedWalls;
    final journeyStep = frame.journeyStep;
    final wallTitlesByMemoryId = frame.wallTitlesByMemoryId;
    final sourceWall = frame.sourceWall;
    final extraWalls = frame.extraWalls;

    return [
      if (_hud.isEnabled(ARHudPanel.anchors))
        ..._buildAnchorOverlays(
          activeProjectedAnchors,
          focusedMemoryId: _focusedMemoryId,
          trailStopNumbers: trailStopNumbers,
          wallTitlesByMemoryId: wallTitlesByMemoryId,
          totalMemoryCount: anchors.length,
        ),
      // Camera-relative guide follows the view; the persistent
      // world pose is resolved from live AR tracking on capture.
      if (_hud.isShown(ARHudPanel.aimGuide))
        const Positioned.fill(
          child: IgnorePointer(
            child: Center(child: _HangingFrameAimPreview()),
          ),
        ),
      // Subtle edge scrims keep controls and status readable
      // over bright skies without dimming the camera centre.
      if (_hud.masterVisible)
        const Positioned.fill(child: ARHudEdgeScrim()),
      _buildTopLeftControls(context),
      if (_hud.isShown(ARHudPanel.statusChips)) _buildStatusChips(),
      if ((_isResumingARSession && _arController != null) ||
          _arResumeError != null)
        Positioned(
          key: const ValueKey('ar_session_interruption_panel'),
          left: ARHudLayout.edgeInset,
          right: ARHudLayout.edgeInset,
          top: ARHudLayout.bannerTop,
          child: ARSessionInterruptionPanel(
            isResuming: _isResumingARSession,
            error: _arResumeError,
            onRestart: _retryARSessionAfterInterruption,
          ),
        ),
      if (_hud.masterVisible &&
          _arController != null &&
          !_poseStatus().hasFreshPose)
        Positioned(
          key: const ValueKey('ar_tracking_recovery_guidance'),
          top: ARHudLayout.bannerTop,
          right: ARHudLayout.edgeInset,
          child: ARTrackingRecoveryHint(
            isRelocalizing: _poseStatus().isRelocalizing,
            guidance: _poseStatus().recoveryGuidance,
            iconColor:
                _poseStatus().color(Theme.of(context).colorScheme),
          ),
        ),
      if (_hud.isShown(ARHudPanel.quickTools))
        _buildTopRightControls(activeProjectedAnchors),
      if (_hud.isShown(ARHudPanel.radar))
        Positioned(
          top: ARHudLayout.bannerTop,
          left: ARHudLayout.edgeInset,
          child: ARRadar(
            anchors: activeProjectedAnchors,
            focusedMemoryId: _focusedMemoryId,
            headingDegrees: _headingDegrees,
            trailStopNumbers: trailStopNumbers,
            isExpanded: _isRadarExpanded,
            onToggle: _toggleRadarExpanded,
            onFocus: _recenterOnAnchor,
          ),
        ),
      // Controls stay reachable while a recording is running so it
      // can always be stopped, even with the rest of the UI hidden.
      if (_hud.isShown(ARHudPanel.bottomPanel) ||
          arCapture.recordingState != ARRecordingState.idle)
        ARBottomPanelDock(
          child: _buildBottomPanel(
            context,
            activeProjectedAnchors,
            viewable.length,
            focusedAnchor,
            linkedWalls,
            journeyStep,
            _journeyTitle,
            sourceWall,
            extraWalls,
            trailStopNumbers,
            arCapabilities,
            arSessionPlan,
            arCapture,
            sceneDiagnostics,
            trailProgress,
            showInfoDashboard:
                _hud.isShown(ARHudPanel.infoDashboard),
            showRecordingPanel:
                _hud.isEnabled(ARHudPanel.recording),
          ),
        ),
    ];
  }
}
