import 'package:flutter_test/flutter_test.dart';
import 'package:ar_engine/ar_engine.dart';

void main() {
  final a = ARCoordinateFrame('session:a');
  final b = ARCoordinateFrame('anchor:b');
  final c = ARCoordinateFrame('object:c');
  final timestamp = DateTime.utc(2026, 12, 23, 6);

  ARSpatialTransform transform(
    ARCoordinateFrame from,
    ARCoordinateFrame to, {
    ARPose pose = const ARPose.identity(),
    DateTime? observedAt,
  }) =>
      ARSpatialTransform(
        sourceFrame: from,
        destinationFrame: to,
        pose: pose,
        observedAt: observedAt ?? timestamp,
      );

  group('ARCoordinateFrame', () {
    test('trims IDs and compares by value', () {
      expect(ARCoordinateFrame(' session:a '), a);
    });

    test('rejects empty IDs', () {
      expect(() => ARCoordinateFrame('  '), throwsArgumentError);
    });
  });

  group('ARSpatialTransform', () {
    test('transforms points and directions with correct semantics', () {
      final value = transform(
        a,
        b,
        pose: ARPose(
          position: const ARVector3(10, 0, 0),
          rotation: ARQuaternion.axisAngle(ARVector3.up, 1.5707963267948966),
        ),
      );
      final point = value.transformPoint(const ARVector3(0, 0, -1));
      final direction = value.transformDirection(const ARVector3(0, 0, -1));
      expect(point.x, closeTo(9, 1e-8));
      expect(point.y, closeTo(0, 1e-8));
      expect(point.z, closeTo(0, 1e-8));
      expect(direction.x, closeTo(-1, 1e-8));
      expect(direction.y, closeTo(0, 1e-8));
      expect(direction.z, closeTo(0, 1e-8));
    });

    test('composes only matching adjacent frames', () {
      final aToB = transform(
        a,
        b,
        pose: const ARPose(
          position: ARVector3(1, 0, 0),
          rotation: ARQuaternion.identity(),
        ),
      );
      final bToC = transform(
        b,
        c,
        pose: const ARPose(
          position: ARVector3(0, 2, 0),
          rotation: ARQuaternion.identity(),
        ),
        observedAt: timestamp.add(const Duration(seconds: 1)),
      );
      final composed = aToB.then(bToC);
      expect(composed.sourceFrame, a);
      expect(composed.destinationFrame, c);
      expect(composed.pose.position, const ARVector3(1, 2, 0));
      expect(composed.observedAt, timestamp);
    });

    test('rejects frame mismatch during composition', () {
      expect(
        () => transform(a, b).then(transform(c, a)),
        throwsArgumentError,
      );
    });

    test('inverse round trips points', () {
      final value = transform(
        a,
        b,
        pose: ARPose(
          position: const ARVector3(2, -1, 4),
          rotation: ARQuaternion.axisAngle(ARVector3.up, 0.7),
        ),
      );
      const point = ARVector3(3, 2, -5);
      final restored = value.inverse.transformPoint(
        value.transformPoint(point),
      );
      expect(restored.x, closeTo(point.x, 1e-8));
      expect(restored.y, closeTo(point.y, 1e-8));
      expect(restored.z, closeTo(point.z, 1e-8));
    });

    test('round trips serialized units and frames', () {
      final value = transform(a, b);
      final restored = ARSpatialTransform.fromMap(value.toMap());
      expect(restored.sourceFrame, a);
      expect(restored.destinationFrame, b);
      expect(restored.observedAt, timestamp);
    });

    test('rejects unsupported units and invalid transforms', () {
      final map = transform(a, b).toMap()
        ..['translationUnit'] = 'centimeter';
      expect(
        () => ARSpatialTransform.fromMap(map),
        throwsFormatException,
      );
      expect(
        () => transform(
          a,
          b,
          pose: const ARPose(
            position: ARVector3(double.nan, 0, 0),
            rotation: ARQuaternion.identity(),
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => transform(
          a,
          a,
          pose: const ARPose(
            position: ARVector3(1, 0, 0),
            rotation: ARQuaternion.identity(),
          ),
        ),
        throwsArgumentError,
      );
    });
  });
}
