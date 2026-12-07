import 'package:ar_engine/ar_engine.dart';
import 'package:jejaku/app/utils/bounded_timers.dart';
import 'package:jejaku/features/ar_viewer/services/hanging_frame_capture.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';

/// Runs the native hit test at [x], [y] (0..1, screen space).
typedef ARHitTester = Future<List<ARHitTestResult>> Function(double x, double y);

/// Where a photo hangs when the person captures it: asks AR what is under the
/// screen centre and lets [HangingFrameCapture] decide the pose.
///
/// Never throws. It returns null, and says why in the AR debug log, when
/// there is no AR session, the camera is not tracking, or the hit test fails
/// or is too slow; callers then store the photo without a surface pose.
class HangingPhotoPoseCapturer {
  HangingPhotoPoseCapturer({
    required BoundedTimers timers,
    required void Function(String message) log,
    DateTime Function()? now,
    this.hitTestTimeout = const Duration(milliseconds: 700),
  })  : _timers = timers,
        _log = log,
        _now = now ?? DateTime.now;

  final Duration hitTestTimeout;
  final BoundedTimers _timers;
  final void Function(String message) _log;
  final DateTime Function() _now;

  /// [hitTest] is null while no AR controller is attached.
  Future<AnchorLocalPose?> capture({
    required ARHitTester? hitTest,
    required ARCamera? camera,
  }) async {
    if (hitTest == null || camera == null || !camera.isTracking) {
      _log(
        'capture_pose skipped: '
        'controller=${hitTest != null} camera=${camera != null} '
        'tracking=${camera?.isTracking}',
      );
      return null;
    }
    try {
      final hits = await _timers.run(hitTest(0.5, 0.5), hitTestTimeout);
      final capture = HangingFrameCapture.fromHits(
        camera: camera,
        hits: hits,
        capturedAt: _now().toUtc(),
      );
      _log(capture.log);
      return capture.pose;
    } on Object catch (error) {
      _log('capture_pose failed: $error');
      return null;
    }
  }
}
