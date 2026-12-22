part of '../ar_viewer_screen.dart';

/// Taking an AR photo from the viewer: capture, review, then either publish
/// straight away or continue to the publish form.
extension _ARViewerSnapshotCapture on _ARViewerScreenState {
  Future<void> _captureARSnapshot() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _refreshViewerPoseFromDeviceSensors();
      var localPose = await _captureHangingPhotoLocalPose();
      final snapshot = await _captureController.captureSnapshot();
      Uint8List? stagedBytes = snapshot.bytes;
      var stagedAt = snapshot.capturedAt;
      var usedVisualFallback = false;
      if (!snapshot.succeeded) {
        stagedBytes = await _frameCapturer.capturePng(requireCamera: true);
        stagedAt = DateTime.now().toUtc();
        usedVisualFallback = stagedBytes != null;
      }
      final message = ARSnapshotStaging.message(
        nativeSucceeded: snapshot.succeeded,
        nativeErrorMessage: snapshot.errorMessage,
        visualFallbackStaged: usedVisualFallback,
      );
      if (!mounted) {
        return;
      }
      if (stagedBytes == null) {
        return _reportMissingSnapshot();
      }
      final reviewCamera = _latestARCamera;
      final choice = await showARSnapshotReviewDialog(
        context: context,
        bytes: stagedBytes,
        placement: localPose,
        onPlacementChanged: (updated) => localPose = updated,
        cameraPosition: reviewCamera?.pose.position,
        cameraForward: ARSnapshotStaging.cameraForward(reviewCamera?.pose),
        needsCalibration: _snapshotNeedsCalibration,
      );
      if (!mounted ||
          choice == null ||
          choice == ARSnapshotReviewResult.retake) {
        return;
      }
      // The review dialog may have replaced the pose; read the final one once
      // so it promotes to non-null below.
      final reviewedPose = localPose;
      final diagnostics = _captureDiagnosticsSnapshot(stagedAt);
      ref.read(captureSessionProvider.notifier).stageARSnapshot(
        capturedAt: stagedAt,
        bytes: stagedBytes,
        localPose: reviewedPose,
        arDiagnostics: ARSnapshotStaging.diagnostics(diagnostics, reviewedPose),
      );
      if (choice == ARSnapshotReviewResult.publishNow) {
        if (_publishBlockedForDemoLocation) {
          // Hand over to the form: its banner explains what is missing
          // instead of silently dropping the person's capture.
          await _openPublishAndFocusPublishedMemory();
          return;
        }
        _publishStagedSnapshotNow();
        return;
      }
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
      await _openPublishAndFocusPublishedMemory();
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(ARSnapshotStaging.failureMessage(error))),
        );
    }
  }

  bool get _publishBlockedForDemoLocation {
    return publishBlockerFor(
          snapshot: ref.read(captureSessionProvider).activeSnapshot,
          requireDeviceLocation:
              ref.read(requireDeviceLocationToPublishProvider),
        ) !=
        null;
  }

  bool get _snapshotNeedsCalibration {
    final readiness = ref
        .read(captureSessionProvider)
        .activeSnapshot
        .captureReadinessLevel;
    return readiness == CaptureReadinessLevel.calibrate;
  }

  /// Publishes the staged snapshot with default settings, exactly where it was
  /// taken, and focuses the new frame.
  void _publishStagedSnapshotNow() {
    final memory = publishCapturedMemory(
      ref,
      CapturePublishOptions.defaults(ref),
    );
    _logFrame('publish_now memory=${memory.id}');
    _showSnack('Published. Your frame is hanging where you took it.');
    _focusPublishedMemory(memory.id);
  }
}
