import 'package:flutter_test/flutter_test.dart';
import 'package:ar_engine/ar_engine.dart';

void main() {
  group('ARTrackingSnapshot', () {
    final now = DateTime.utc(2026, 12, 23, 10);

    test('normalizes legacy tracking and failure reasons', () {
      final snapshot = ARTrackingSnapshot.fromLegacy(
        state: ARTrackingState.initializing,
        failureReason: ARTrackingFailureReason.relocalizing,
        observedAt: now,
        lastFrameAt: now,
        provider: 'arkit',
        providerReasonCode: 'worldTracking_limited',
      );

      expect(snapshot.phase, ARTrackingPhase.relocalizing);
      expect(snapshot.reason, ARTrackingReason.relocalizing);
      expect(snapshot.providerReasonCode, 'worldTracking_limited');
    });

    test('requires a fresh non-future frame for placement', () {
      final fresh = ARTrackingSnapshot(
        phase: ARTrackingPhase.tracking,
        reason: ARTrackingReason.none,
        observedAt: now,
        lastFrameAt: now.subtract(const Duration(milliseconds: 500)),
      );
      final future = ARTrackingSnapshot(
        phase: ARTrackingPhase.tracking,
        reason: ARTrackingReason.none,
        observedAt: now,
        lastFrameAt: now.add(const Duration(seconds: 1)),
      );

      expect(fresh.canStartPlacement(now: now), isTrue);
      expect(
        fresh.canStartPlacement(
          now: now,
          maxFrameAge: const Duration(milliseconds: 100),
        ),
        isFalse,
      );
      expect(future.canStartPlacement(now: now), isFalse);
    });

    test('unknown serialized values fail closed and retain provider code', () {
      final snapshot = ARTrackingSnapshot.fromMap({
        'phase': 'futurePhase',
        'reason': 'futureReason',
        'observedAt': now.toIso8601String(),
        'provider': 'future-provider',
        'providerReasonCode': 'vendor_specific_42',
      });

      expect(snapshot.phase, ARTrackingPhase.unavailable);
      expect(snapshot.reason, ARTrackingReason.unknown);
      expect(snapshot.providerReasonCode, 'vendor_specific_42');
    });

    test('round trips normalized state', () {
      final original = ARTrackingSnapshot(
        phase: ARTrackingPhase.limited,
        reason: ARTrackingReason.insufficientFeatures,
        observedAt: now,
        lastFrameAt: now.subtract(const Duration(milliseconds: 50)),
        provider: 'arcore',
        providerReasonCode: 'INSUFFICIENT_FEATURES',
        detail: 'Move toward a textured surface.',
      );

      expect(
        ARTrackingSnapshot.fromMap(original.toMap()).toMap(),
        original.toMap(),
      );
    });
  });

  group('ARTrackingTransition and recovery', () {
    final now = DateTime.utc(2026, 12, 23);
    ARTrackingSnapshot state(ARTrackingPhase phase) => ARTrackingSnapshot(
          phase: phase,
          reason: ARTrackingReason.none,
          observedAt: now,
          lastFrameAt: now,
        );

    test('recovery from lost tracking requires spatial revalidation', () {
      final transition = ARTrackingTransition.between(
        state(ARTrackingPhase.lost),
        state(ARTrackingPhase.tracking),
      );
      final recovery = ARTrackingRecovery.fromTransition(
        transition,
        requireUserConfirmation: true,
      );

      expect(transition.enteredTracking, isTrue);
      expect(transition.requiresSpatialRevalidation, isTrue);
      expect(recovery.requiresAnchorRevalidation, isTrue);
      expect(recovery.requiresHitTestRefresh, isTrue);
      expect(recovery.isComplete(
        anchorsRevalidated: true,
        hitTestsRefreshed: true,
      ), isFalse);
      expect(recovery.isComplete(
        anchorsRevalidated: true,
        hitTestsRefreshed: true,
        userConfirmed: true,
      ), isTrue);
    });

    test('continuous tracking does not trigger recovery', () {
      final transition = ARTrackingTransition.between(
        state(ARTrackingPhase.tracking),
        state(ARTrackingPhase.tracking),
      );

      expect(transition.requiresSpatialRevalidation, isFalse);
      expect(
        ARTrackingRecovery.fromTransition(transition)
            .requiresAnchorRevalidation,
        isFalse,
      );
    });
  });

  test('capability normalization preserves unknown separately', () {
    expect(
      arFeatureAvailabilityFromValue(true),
      ARFeatureAvailability.supported,
    );
    expect(
      arFeatureAvailabilityFromValue(false),
      ARFeatureAvailability.unsupported,
    );
    expect(
      arFeatureAvailabilityFromValue(null),
      ARFeatureAvailability.unknown,
    );
  });
}
