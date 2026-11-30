part of '../ar_viewer_screen.dart';

/// Applies the central frame visibility policy to the projected frames.
///
/// Everything the viewer draws or counts comes from the returned list. The
/// eligible list (who may see a frame, wherever they stand) is kept only for
/// guidance toward a trail stop, and is never drawn.
extension _ARViewerVisibility on _ARViewerScreenState {
  List<ARMemoryProjection> _applyFrameVisibility(
    List<ARMemoryProjection> projected,
  ) {
    final policy = ref.watch(frameVisibilityPolicyProvider);
    final viewer = ref.watch(frameViewerContextProvider);
    _frameVisibility = policy.resolve(
      projected,
      viewer,
      previouslyViewableIds: _frameVisibility.viewableIds,
    );
    return _frameVisibility.viewable;
  }

  /// Who may see a frame wherever they stand; guidance only, never drawn.
  List<ARMemoryProjection> get _eligibleAnchors => _frameVisibility.eligible;

  List<ARMemoryProjection> _activeProjectedAnchors(
    List<ARMemoryProjection> anchors,
    Map<String, int> trailStopNumbers,
  ) {
    return const ARRoutePlanner().activeAnchors(
      anchors,
      trailStopNumbers: trailStopNumbers,
      routeMemoryIds: _journeyMemoryIds,
      focusedMemoryId: _focusedMemoryId,
    );
  }
}
