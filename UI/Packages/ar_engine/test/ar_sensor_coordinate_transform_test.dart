import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final quarterTurn = ARSensorCoordinateTransform(
    sourceFrameId: 'sensor-natural',
    targetFrameId: 'display-rotated',
    rotationRowMajor: const <double>[
      0, -1, 0,
      1, 0, 0,
      0, 0, 1,
    ],
  );

  test('maps vectors with an explicit right-handed rotation', () {
    expect(
      quarterTurn.transformVector(const ARVector3(1, 0, 0)),
      const ARVector3(0, 1, 0),
    );
    expect(
      quarterTurn.transformVector(const ARVector3(0, 0, 2)),
      const ARVector3(0, 0, 2),
    );
  });

  test('inverse and composition preserve frame direction', () {
    expect(
      quarterTurn.inverse.transformVector(const ARVector3(0, 1, 0)),
      const ARVector3(1, 0, 0),
    );
    final next = ARSensorCoordinateTransform(
      sourceFrameId: 'display-rotated',
      targetFrameId: 'world-local',
      rotationRowMajor: const <double>[
        1, 0, 0,
        0, 0, -1,
        0, 1, 0,
      ],
    );
    final composed = quarterTurn.then(next);
    final sequential = next.transformVector(
      quarterTurn.transformVector(const ARVector3(1, 2, 3)),
    );
    expect(
      composed.transformVector(const ARVector3(1, 2, 3)),
      sequential,
    );
    expect(composed.sourceFrameId, 'sensor-natural');
    expect(composed.targetFrameId, 'world-local');
  });

  test('observation transform preserves units and native timing', () {
    final observedAt = DateTime.utc(2026, 12, 26);
    final sample = ARSensorObservation(
      kind: ARSensorObservationKind.gyroscope,
      observedAt: observedAt,
      x: 1,
      y: 0,
      z: 0,
      unit: ARSensorObservationUnit.radiansPerSecond,
      accuracy: ARSensorObservationAccuracy.high,
      sourceTimestampNanos: 123456789,
      coordinateFrameId: 'android.sensor-event.device',
    );
    final mapped = quarterTurn.transformObservation(sample);
    expect(mapped.kind, sample.kind);
    expect(mapped.unit, sample.unit);
    expect(mapped.accuracy, sample.accuracy);
    expect(mapped.observedAt, observedAt);
    expect(mapped.sourceTimestampNanos, 123456789);
    expect(mapped.coordinateFrameId, 'android.sensor-event.device');
    expect(ARVector3(mapped.x, mapped.y, mapped.z), const ARVector3(0, 1, 0));
  });

  test('rejects reflections, scaling, malformed matrices and frame mismatch', () {
    expect(
      () => ARSensorCoordinateTransform(
        sourceFrameId: 'a',
        targetFrameId: 'b',
        rotationRowMajor: const <double>[
          -1, 0, 0,
          0, 1, 0,
          0, 0, 1,
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => ARSensorCoordinateTransform(
        sourceFrameId: 'a',
        targetFrameId: 'b',
        rotationRowMajor: const <double>[
          2, 0, 0,
          0, 1, 0,
          0, 0, 1,
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => ARSensorCoordinateTransform(
        sourceFrameId: 'a',
        targetFrameId: 'b',
        rotationRowMajor: const <double>[1, 0, 0],
      ),
      throwsArgumentError,
    );
    final unrelated = ARSensorCoordinateTransform(
      sourceFrameId: 'other',
      targetFrameId: 'world',
      rotationRowMajor: const <double>[
        1, 0, 0,
        0, 1, 0,
        0, 0, 1,
      ],
    );
    expect(() => quarterTurn.then(unrelated), throwsArgumentError);
  });
}
