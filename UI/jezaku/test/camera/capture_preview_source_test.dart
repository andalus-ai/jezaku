import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/models/capture_sensor_snapshot.dart';
import 'package:jejaku/features/camera/services/capture_preview_source.dart';
import 'package:jejaku/features/camera/services/safe_capture_preview_service.dart';

const _snapshot = CaptureSensorSnapshot(
  latitude: -6.9175,
  longitude: 107.6191,
  altitudeMeters: 714.2,
  headingDegrees: 90,
  pitchDegrees: -2,
  rollDegrees: 0.4,
  gpsAccuracyMeters: 3.2,
  anchorType: 'Hybrid geo/orientation',
  captureSource: 'GPS + compass + gyro',
);

class _RecordingRenderer extends SafeCapturePreviewService {
  _RecordingRenderer();

  final List<DateTime> renderedAt = <DateTime>[];
  final Uint8List bytes = Uint8List.fromList([9, 9, 9]);

  @override
  Future<Uint8List?> renderPreview({
    required CaptureSensorSnapshot snapshot,
    required DateTime capturedAt,
    Size size = const Size(720, 960),
  }) async {
    renderedAt.add(capturedAt);
    return bytes;
  }
}

void main() {
  final fixedNow = DateTime.utc(2026, 12, 3, 10);

  test('uses the live camera frame when it arrives in time', () async {
    final renderer = _RecordingRenderer();
    final live = Uint8List.fromList([1, 2, 3]);

    final bytes = await captureRenderedPreview(
      captureLive: () async => live,
      snapshot: () => _snapshot,
      renderer: renderer,
    );

    expect(bytes, live);
    expect(renderer.renderedAt, isEmpty);
  });

  test('renders from the sensors when there is no live preview', () async {
    final renderer = _RecordingRenderer();

    final bytes = await captureRenderedPreview(
      captureLive: () => null,
      snapshot: () => _snapshot,
      renderer: renderer,
      now: () => fixedNow,
    );

    expect(bytes, renderer.bytes);
    expect(renderer.renderedAt, [fixedNow]);
  });

  test('renders from the sensors when the live frame is null or empty',
      () async {
    final renderer = _RecordingRenderer();

    final fromNull = await captureRenderedPreview(
      captureLive: () async => null,
      snapshot: () => _snapshot,
      renderer: renderer,
    );
    final fromEmpty = await captureRenderedPreview(
      captureLive: () async => Uint8List(0),
      snapshot: () => _snapshot,
      renderer: renderer,
    );

    expect(fromNull, renderer.bytes);
    expect(fromEmpty, renderer.bytes);
    expect(renderer.renderedAt, hasLength(2));
  });

  test('does not wait forever for a camera that never answers', () async {
    final renderer = _RecordingRenderer();
    final never = Completer<Uint8List?>();

    final bytes = await captureRenderedPreview(
      captureLive: () => never.future,
      snapshot: () => _snapshot,
      renderer: renderer,
      timeout: const Duration(milliseconds: 20),
    );

    expect(bytes, renderer.bytes);
    expect(renderer.renderedAt, hasLength(1));
  });

  test('an error from the live camera reaches the caller', () async {
    final renderer = _RecordingRenderer();

    await expectLater(
      captureRenderedPreview(
        captureLive: () => Future<Uint8List?>.error(StateError('camera')),
        snapshot: () => _snapshot,
        renderer: renderer,
      ),
      throwsStateError,
    );
    expect(renderer.renderedAt, isEmpty);
  });
}
