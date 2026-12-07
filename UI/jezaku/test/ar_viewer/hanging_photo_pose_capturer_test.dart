import 'dart:async';

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/app/utils/bounded_timers.dart';
import 'package:jejaku/features/ar_viewer/services/hanging_photo_pose_capturer.dart';

final _now = DateTime.utc(2026, 12, 7, 10);

ARCamera _camera({ARTrackingState state = ARTrackingState.tracking}) {
  return ARCamera(
    pose: const ARPose(
      position: ARVector3(1, 1.5, 2),
      rotation: ARQuaternion.identity(),
    ),
    projectionMatrix: ARMatrix4.identity(),
    viewMatrix: ARMatrix4.identity(),
    trackingState: state,
    intrinsics: const [],
    imageResolution: const [],
  );
}

class _Harness {
  final logs = <String>[];
  final timers = BoundedTimers();
  final taps = <(double, double)>[];

  HangingPhotoPoseCapturer capturer({
    Duration timeout = const Duration(milliseconds: 700),
  }) {
    return HangingPhotoPoseCapturer(
      timers: timers,
      log: logs.add,
      now: () => _now,
      hitTestTimeout: timeout,
    );
  }

  ARHitTester hitTest(Future<List<ARHitTestResult>> Function() result) {
    return (x, y) {
      taps.add((x, y));
      return result();
    };
  }
}

void main() {
  test('without an AR controller it skips and says why', () async {
    final h = _Harness();

    final pose = await h.capturer().capture(hitTest: null, camera: _camera());

    expect(pose, isNull);
    expect(h.logs.single, contains('capture_pose skipped'));
    expect(h.logs.single, contains('controller=false'));
  });

  test('without a camera it skips and says why', () async {
    final h = _Harness();

    final pose = await h.capturer().capture(
          hitTest: h.hitTest(() async => const []),
          camera: null,
        );

    expect(pose, isNull);
    expect(h.taps, isEmpty);
    expect(h.logs.single, contains('camera=false'));
  });

  test('a camera that is not tracking is not used', () async {
    final h = _Harness();

    final pose = await h.capturer().capture(
          hitTest: h.hitTest(() async => const []),
          camera: _camera(state: ARTrackingState.paused),
        );

    expect(pose, isNull);
    expect(h.taps, isEmpty);
    expect(h.logs.single, contains('tracking=false'));
  });

  test('hit tests the screen centre and hangs the frame in free space',
      () async {
    final h = _Harness();

    final pose = await h.capturer().capture(
          hitTest: h.hitTest(() async => const []),
          camera: _camera(),
        );

    expect(h.taps, [(0.5, 0.5)]);
    expect(pose, isNotNull);
    expect(pose!.capturedAt, _now);
    expect(pose.surfaceType, 'hangingPhotoFrame');
    expect(h.logs.single, startsWith('capture_pose saved '));
  });

  test('a failing hit test is logged and yields no pose', () async {
    final h = _Harness();

    final pose = await h.capturer().capture(
          hitTest: h.hitTest(() async => throw StateError('native boom')),
          camera: _camera(),
        );

    expect(pose, isNull);
    expect(h.logs.single, startsWith('capture_pose failed: '));
    expect(h.logs.single, contains('native boom'));
  });

  test('a hit test that is too slow times out without a pose', () async {
    final h = _Harness();
    final never = Completer<List<ARHitTestResult>>();

    final pose = await h
        .capturer(timeout: const Duration(milliseconds: 20))
        .capture(hitTest: h.hitTest(() => never.future), camera: _camera());

    expect(pose, isNull);
    expect(h.logs.single, startsWith('capture_pose failed: '));
    expect(h.logs.single, contains('Timed out'));
  });
}
