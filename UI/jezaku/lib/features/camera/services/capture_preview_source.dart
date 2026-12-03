import 'dart:typed_data';

import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/safe_capture_preview_service.dart';

/// How long the live camera gets to hand over a frame before the capture falls
/// back to a rendered preview.
const livePreviewCaptureTimeout = Duration(milliseconds: 1900);

/// The picture that goes with a capture: a JPEG of the live camera if it
/// delivers one in time, otherwise a preview rendered from the sensor
/// snapshot. A capture is never blocked on a camera that is slow, missing or
/// returns an empty frame.
///
/// [captureLive] returns null when there is no live preview to ask.
Future<Uint8List?> captureRenderedPreview({
  required Future<Uint8List?>? Function() captureLive,
  required CaptureSensorSnapshot Function() snapshot,
  Duration timeout = livePreviewCaptureTimeout,
  SafeCapturePreviewService renderer = const SafeCapturePreviewService(),
  DateTime Function()? now,
}) async {
  final live = captureLive();
  // Re-wrap so the timeout's `null` is valid whatever the runtime type of the
  // camera's future is (a `Future<Uint8List>` would reject it).
  final liveBytes = live == null
      ? null
      : await Future<Uint8List?>.value(live).timeout(
          timeout,
          onTimeout: () => null,
        );
  if (liveBytes != null && liveBytes.isNotEmpty) {
    return liveBytes;
  }
  return renderer.renderPreview(
    snapshot: snapshot(),
    capturedAt: (now ?? DateTime.now)(),
  );
}
