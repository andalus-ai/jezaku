import 'package:flutter_test/flutter_test.dart';
import 'package:ar_engine/src/ar_display_orientation.dart';

void main() {
  group('ARDisplayOrientationObservation', () {
    test('round trips orientation, timestamp, source and display identity', () {
      final original = ARDisplayOrientationObservation(
        orientation: ARDisplayOrientation.landscapeLeft,
        observedAt: DateTime.utc(2026, 12, 27, 10),
        source: 'android.display.rotation',
        displayId: 'display-0',
      );

      final decoded = ARDisplayOrientationObservation.fromMap(original.toMap());

      expect(decoded, isNotNull);
      expect(decoded!.orientation, ARDisplayOrientation.landscapeLeft);
      expect(decoded.observedAt, original.observedAt);
      expect(decoded.source, original.source);
      expect(decoded.displayId, 'display-0');
    });

    test('preserves unknown orientation instead of guessing', () {
      final decoded = ARDisplayOrientationObservation.fromMap(<String, Object?>{
        'orientation': 'unknown',
        'observedAtEpochMillis': 1,
        'source': 'custom.adapter',
      });

      expect(decoded, isNotNull);
      expect(decoded!.hasKnownOrientation, isFalse);
      expect(decoded.displayId, isNull);
    });

    test('rejects unknown enum values and malformed metadata', () {
      expect(
        ARDisplayOrientationObservation.fromMap(<String, Object?>{
          'orientation': 'diagonal',
          'observedAtEpochMillis': 1,
          'source': 'adapter',
        }),
        isNull,
      );
      expect(
        ARDisplayOrientationObservation.fromMap(<String, Object?>{
          'orientation': 'portrait',
          'observedAtEpochMillis': 1,
          'source': ' ',
        }),
        isNull,
      );
    });

    test('freshness rejects stale, future and negative-age-limit values', () {
      final observation = ARDisplayOrientationObservation(
        orientation: ARDisplayOrientation.portrait,
        observedAt: DateTime.utc(2026, 12, 27, 10),
        source: 'test',
      );
      final now = DateTime.utc(2026, 12, 27, 10, 0, 1);

      expect(observation.isFreshAt(now, maxAge: const Duration(seconds: 2)), isTrue);
      expect(observation.isFreshAt(now, maxAge: const Duration(milliseconds: 500)), isFalse);
      expect(
        observation.isFreshAt(
          DateTime.utc(2026, 12, 27, 9, 59, 59),
          maxAge: const Duration(seconds: 2),
        ),
        isFalse,
      );
      expect(observation.isFreshAt(now, maxAge: const Duration(seconds: -1)), isFalse);
    });
  });
}
