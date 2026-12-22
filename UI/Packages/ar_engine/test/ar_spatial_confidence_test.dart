import 'package:flutter_test/flutter_test.dart';
import 'package:ar_engine/ar_engine.dart';

void main() {
  final now = DateTime.utc(2026, 12, 23, 6);

  ARSpatialConfidence sample({
    ARSpatialQuality quality = ARSpatialQuality.good,
    bool tracking = true,
    double? horizontal = 0.8,
    double? vertical = 1.2,
    double? heading = 2.0,
    DateTime? observedAt,
  }) =>
      ARSpatialConfidence(
        quality: quality,
        observedAt: observedAt ?? now,
        source: 'arcore+gnss',
        horizontalUncertaintyMeters: horizontal,
        verticalUncertaintyMeters: vertical,
        headingUncertaintyDegrees: heading,
        isTracking: tracking,
      );

  group('ARSpatialConfidence', () {
    test('accepts fresh good observations within use-case limits', () {
      expect(
        sample().supportsPrecisionSensitivePlacement(
          now: now,
          maxAge: const Duration(seconds: 2),
          maxHorizontalUncertaintyMeters: 1,
          maxVerticalUncertaintyMeters: 2,
          maxHeadingUncertaintyDegrees: 3,
        ),
        isTrue,
      );
    });

    test('unknown uncertainty fails closed', () {
      expect(
        sample(horizontal: null).supportsPrecisionSensitivePlacement(
          now: now,
          maxAge: const Duration(seconds: 2),
          maxHorizontalUncertaintyMeters: 1,
          maxVerticalUncertaintyMeters: 2,
          maxHeadingUncertaintyDegrees: 3,
        ),
        isFalse,
      );
    });

    test('limited quality or lost tracking fails closed', () {
      expect(
        sample(quality: ARSpatialQuality.limited)
            .supportsPrecisionSensitivePlacement(
          now: now,
          maxAge: const Duration(seconds: 2),
          maxHorizontalUncertaintyMeters: 1,
          maxVerticalUncertaintyMeters: 2,
          maxHeadingUncertaintyDegrees: 3,
        ),
        isFalse,
      );
      expect(
        sample(tracking: false).supportsPrecisionSensitivePlacement(
          now: now,
          maxAge: const Duration(seconds: 2),
          maxHorizontalUncertaintyMeters: 1,
          maxVerticalUncertaintyMeters: 2,
          maxHeadingUncertaintyDegrees: 3,
        ),
        isFalse,
      );
    });

    test('stale and future observations fail freshness check', () {
      expect(
        sample(observedAt: now.subtract(const Duration(seconds: 5)))
            .isFreshAt(now, const Duration(seconds: 2)),
        isFalse,
      );
      expect(
        sample(observedAt: now.add(const Duration(seconds: 1)))
            .isFreshAt(now, const Duration(seconds: 2)),
        isFalse,
      );
    });

    test('round trips without converting unknown uncertainty to zero', () {
      final original = sample(vertical: null);
      final restored = ARSpatialConfidence.fromMap(original.toMap());
      expect(restored.quality, original.quality);
      expect(restored.verticalUncertaintyMeters, isNull);
      expect(restored.source, original.source);
    });

    test('rejects invalid uncertainty during deserialization', () {
      final map = sample().toMap()
        ..['horizontalUncertaintyMeters'] = -1;
      expect(
        () => ARSpatialConfidence.fromMap(map),
        throwsFormatException,
      );
    });
  });
}
