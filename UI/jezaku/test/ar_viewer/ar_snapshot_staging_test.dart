import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_snapshot_staging.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';

const _pose = AnchorLocalPose(
  x: 1,
  y: 2,
  z: -3,
  qx: 0,
  qy: 0,
  qz: 0,
  qw: 1,
  distanceMeters: 2.5,
);

void main() {
  group('message', () {
    test('a native snapshot is announced as staged', () {
      expect(
        ARSnapshotStaging.message(
          nativeSucceeded: true,
          visualFallbackStaged: false,
        ),
        ARSnapshotStaging.nativeStagedMessage,
      );
    });

    test('a working visual fallback replaces the native error', () {
      expect(
        ARSnapshotStaging.message(
          nativeSucceeded: false,
          nativeErrorMessage: 'Native capture failed',
          visualFallbackStaged: true,
        ),
        ARSnapshotStaging.visualStagedMessage,
      );
    });

    test('with no image at all the native reason is shown', () {
      expect(
        ARSnapshotStaging.message(
          nativeSucceeded: false,
          nativeErrorMessage: 'Native capture failed',
          visualFallbackStaged: false,
        ),
        'Native capture failed',
      );
    });

    test('and a generic line when there is no reason either', () {
      expect(
        ARSnapshotStaging.message(
          nativeSucceeded: false,
          visualFallbackStaged: false,
        ),
        ARSnapshotStaging.unavailableMessage,
      );
    });
  });

  test('failureMessage names the error', () {
    expect(ARSnapshotStaging.failureMessage('boom'), 'AR snapshot failed: boom');
  });

  group('diagnostics', () {
    test('without a surface pose it is the base diagnostics', () {
      expect(
        ARSnapshotStaging.diagnostics(const {'a': 1}, null),
        {'a': 1},
      );
    });

    test('with a surface pose it adds the pose and its label', () {
      final result = ARSnapshotStaging.diagnostics(const {'a': 1}, _pose);

      expect(result['a'], 1);
      expect(result['localSurfacePose'], _pose.toMap());
      expect(result['localSurfacePoseLabel'], _pose.surfaceLabel);
    });

    test('does not change the base map', () {
      final base = <String, Object?>{'a': 1};
      ARSnapshotStaging.diagnostics(base, _pose);

      expect(base, {'a': 1});
    });
  });

  group('cameraForward', () {
    test('looks straight ahead until AR reports a camera', () {
      expect(ARSnapshotStaging.cameraForward(null), ARVector3.forward);
    });

    test('an unrotated camera looks straight ahead', () {
      final forward = ARSnapshotStaging.cameraForward(const ARPose.identity());

      expect(forward.x, closeTo(0, 1e-9));
      expect(forward.y, closeTo(0, 1e-9));
      expect(forward.z, closeTo(-1, 1e-9));
    });

    test('a camera turned a quarter turn about Y looks sideways', () {
      const half = 0.7071067811865476;
      final forward = ARSnapshotStaging.cameraForward(
        const ARPose(
          position: ARVector3.zero(),
          rotation: ARQuaternion(0, half, 0, half),
        ),
      );

      expect(forward.x.abs(), closeTo(1, 1e-9));
      expect(forward.y, closeTo(0, 1e-9));
      expect(forward.z, closeTo(0, 1e-9));
    });
  });
}
