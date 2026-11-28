import 'dart:math' as math;

import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/services/hanging_frame_capture.dart';

final _capturedAt = DateTime.utc(2026, 11, 29, 4, 30);

ARCamera _camera({
  ARVector3 position = const ARVector3(1, 1.5, 2),
  ARQuaternion rotation = const ARQuaternion.identity(),
}) {
  return ARCamera(
    pose: ARPose(position: position, rotation: rotation),
    projectionMatrix: ARMatrix4.identity(),
    viewMatrix: ARMatrix4.identity(),
    trackingState: ARTrackingState.tracking,
    intrinsics: const [],
    imageResolution: const [],
  );
}

ARHitTestResult _hit(
  ARHitTestResultType type, {
  ARVector3 position = const ARVector3(0.5, 1.2, -2),
  double distance = 2,
  String? planeId,
  double confidence = 0.9,
  ARQuaternion rotation = const ARQuaternion.identity(),
}) {
  return ARHitTestResult(
    type: type,
    worldPose: ARPose(position: position, rotation: rotation),
    distance: distance,
    planeId: planeId,
    confidence: confidence,
  );
}

void main() {
  group('free space (no vertical surface)', () {
    test('with no hits the frame floats along the camera ray', () {
      final camera = _camera();
      final forward = camera.pose.rotation.rotateVector(ARVector3.forward);
      final expected =
          camera.pose.position +
          forward.normalized * HangingFrameCapture.fallbackDistanceMeters;

      final result = HangingFrameCapture.fromHits(
        camera: camera,
        hits: const [],
        capturedAt: _capturedAt,
      );

      final pose = result.pose!;
      expect(pose.x, closeTo(expected.x, 1e-9));
      expect(pose.y, closeTo(expected.y, 1e-9));
      expect(pose.z, closeTo(expected.z, 1e-9));
      expect(pose.distanceMeters, closeTo(1.5, 1e-9));
      expect(pose.confidence, HangingFrameCapture.fallbackConfidence);
      expect(pose.planeId, isNull);
      expect(pose.surfaceType, 'hangingPhotoFrame');
      expect(pose.capturedAt, _capturedAt);
      expect(result.log, startsWith('capture_pose saved '));
      expect(result.log, contains('usedVerticalSurface=false'));
    });

    test('a horizontal plane hit is ignored in favour of free space', () {
      final result = HangingFrameCapture.fromHits(
        camera: _camera(),
        hits: [
          _hit(
            ARHitTestResultType.plane,
            planeId: 'floor',
            distance: 1.1,
            // Identity rotation: the plane normal points up, so it is a floor.
          ),
        ],
        capturedAt: _capturedAt,
      );

      final pose = result.pose!;
      expect(pose.planeId, isNull);
      expect(pose.confidence, HangingFrameCapture.fallbackConfidence);
      expect(pose.distanceMeters, closeTo(1.5, 1e-9));
      expect(result.log, contains('hits=1'));
      expect(result.log, contains('usedVerticalSurface=false'));
    });

    test('pitched cameras keep the frame on the full ray, not flattened', () {
      // Look 30 degrees up: the free-space frame must rise above eye level.
      final camera = _camera(
        rotation: ARQuaternion.axisAngle(
          const ARVector3(1, 0, 0),
          math.pi / 6,
        ),
      );

      final pose = HangingFrameCapture.fromHits(
        camera: camera,
        hits: const [],
        capturedAt: _capturedAt,
      ).pose!;

      expect(pose.y, isNot(closeTo(camera.pose.position.y, 1e-6)));
      expect(pose.distanceMeters, closeTo(1.5, 1e-9));
    });
  });

  group('vertical surface', () {
    test('a vertical plane hit pins the frame to the wall', () {
      final result = HangingFrameCapture.fromHits(
        camera: _camera(),
        hits: [
          _hit(
            ARHitTestResultType.estimatedVerticalPlane,
            position: const ARVector3(0.5, 1.2, -2),
            distance: 3.2,
            planeId: 'wall-1',
            confidence: 0.8,
          ),
        ],
        capturedAt: _capturedAt,
      );

      final pose = result.pose!;
      expect([pose.x, pose.y, pose.z], [0.5, 1.2, -2]);
      expect(pose.distanceMeters, 3.2);
      expect(pose.planeId, 'wall-1');
      expect(pose.confidence, 0.8);
      expect(result.log, contains('usedVerticalSurface=true'));
      expect(result.log, contains('distance=3.200'));
    });

    test('a blank plane id is stored as null', () {
      final pose = HangingFrameCapture.fromHits(
        camera: _camera(),
        hits: [
          _hit(ARHitTestResultType.estimatedVerticalPlane, planeId: '   '),
        ],
        capturedAt: _capturedAt,
      ).pose!;

      expect(pose.planeId, isNull);
    });

    test('the nearest vertical surface wins over a nearer floor', () {
      final pose = HangingFrameCapture.fromHits(
        camera: _camera(),
        hits: [
          _hit(
            ARHitTestResultType.plane,
            position: const ARVector3(0, 0, -0.5),
            distance: 0.5,
            planeId: 'floor',
          ),
          _hit(
            ARHitTestResultType.estimatedVerticalPlane,
            position: const ARVector3(0, 1, -3),
            distance: 3,
            planeId: 'wall',
          ),
        ],
        capturedAt: _capturedAt,
      ).pose!;

      expect(pose.planeId, 'wall');
      expect(pose.z, -3);
    });
  });

  group('orientation', () {
    test('the frame is upright and faces the camera heading', () {
      // Pitched camera: yaw-only rotation must drop the pitch.
      final camera = _camera(
        rotation: ARQuaternion.axisAngle(
          const ARVector3(1, 0, 0),
          math.pi / 6,
        ),
      );

      final pose = HangingFrameCapture.fromHits(
        camera: camera,
        hits: const [],
        capturedAt: _capturedAt,
      ).pose!;

      // Pure pitch has no horizontal heading change, so the yaw rotation is
      // identity: no tilt leaks into the saved pose.
      expect(pose.qx, closeTo(0, 1e-9));
      expect(pose.qy, closeTo(0, 1e-9));
      expect(pose.qz, closeTo(0, 1e-9));
      expect(pose.qw, closeTo(1, 1e-9));
    });
  });
}
