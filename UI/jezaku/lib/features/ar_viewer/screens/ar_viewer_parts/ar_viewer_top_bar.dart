part of '../ar_viewer_screen.dart';

/// Top-of-screen HUD controls, kept out of the (very large) screen state.
///
/// Everything except Back and the Hide/Show UI button is hidden while
/// `_hud.masterVisible` is false.
extension _ARViewerTopBar on _ARViewerScreenState {
  void _showHudSettingsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ARHudSettingsSheet(
        initial: _hud,
        onChanged: _applyHudState,
      ),
    );
  }

  void _toggleHudVisibility() => _applyHudState(_hud.toggledMaster());

  void _toggleAnchorCards() => _applyHudState(
        _hud.withPanel(
          ARHudPanel.anchors,
          enabled: !_hud.isEnabled(ARHudPanel.anchors),
        ),
      );

  /// Back, Hide/Show UI and (when visible) HUD settings.
  Widget _buildTopLeftControls(BuildContext context) {
    return Positioned(
      top: 16,
      left: 16,
      child: ARTopLeftControls(
        isHudVisible: _hud.masterVisible,
        onBack: () => Navigator.maybePop(context),
        onToggleHud: _toggleHudVisibility,
        onOpenSettings: () => _showHudSettingsSheet(context),
      ),
    );
  }

  /// Placement-quality and pose-source chips on their own row.
  Widget _buildStatusChips() {
    return Positioned(
      top: 68,
      left: 16,
      right: 16,
      child: ValueListenableBuilder<JejakuGeospatialAssessment>(
        valueListenable: _placementAssessment,
        builder: (context, assessment, _) {
          final poseStatus = _poseStatus();
          return Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ARPlacementQualityChip(
                key: const ValueKey('ar_placement_quality_chip'),
                assessment: assessment,
              ),
              HudPill(
                key: const ValueKey('ar_pose_source_status'),
                icon: poseStatus.icon,
                label: poseStatus.shortLabel,
                color: poseStatus.color(Theme.of(context).colorScheme),
                tooltip: poseStatus.sourceDetail,
              ),
            ],
          );
        },
      ),
    );
  }

  /// Recenter and photo-card visibility buttons.
  Widget _buildTopRightControls(List<ARMemoryProjection> activeProjectedAnchors) {
    return Positioned(
      top: 16,
      right: 16,
      child: ARTopRightControls(
        areCardsShown: _hud.isEnabled(ARHudPanel.anchors),
        onRecenter: () => _recenterOnNearest(activeProjectedAnchors),
        onToggleCards: _toggleAnchorCards,
      ),
    );
  }
}
