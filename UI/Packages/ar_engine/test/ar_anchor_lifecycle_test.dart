import 'package:flutter_test/flutter_test.dart';
import 'package:ar_engine/ar_engine.dart';

void main() {
  final now = DateTime.utc(2026, 12, 23, 12);

  ARTrackingSnapshot trackingAt(DateTime at) => ARTrackingSnapshot(
        phase: ARTrackingPhase.tracking,
        reason: ARTrackingReason.none,
        observedAt: at,
        lastFrameAt: at,
        provider: 'arcore',
      );

  ARSpatialConfidence goodConfidence(DateTime at) => ARSpatialConfidence(
        quality: ARSpatialQuality.good,
        observedAt: at,
        source: 'arcore-vps',
        horizontalUncertaintyMeters: 0.15,
        verticalUncertaintyMeters: 0.25,
        headingUncertaintyDegrees: 3,
        isTracking: true,
      );

  ARAnchorLifecycle anchor({
    ARAnchorPersistenceScope persistence = ARAnchorPersistenceScope.sessionOnly,
    ARAnchorLifecycleStatus status = ARAnchorLifecycleStatus.tracking,
    ARSpatialConfidence? confidence,
    DateTime? expiresAt,
    DateTime? observedAt,
  }) =>
      ARAnchorLifecycle(
        id: 'jezaku-anchor-1',
        provider: 'arcore',
        providerAnchorId: 'native-anchor-77',
        sessionId: 'session-a',
        frameId: 'arcore:session-a:world',
        persistence: persistence,
        status: status,
        createdAt: now.subtract(const Duration(minutes: 1)),
        observedAt: observedAt ?? now,
        expiresAt: expiresAt,
        confidence: confidence ?? goodConfidence(now),
      );

  ARAnchorUsability assess(
    ARAnchorLifecycle value, {
    DateTime? instant,
    ARTrackingSnapshot? tracking,
    String? expectedProvider,
    String? expectedSessionId,
  }) =>
      value.assessUsability(
        now: instant ?? now,
        maxTrackingFrameAge: const Duration(seconds: 2),
        maxConfidenceAge: const Duration(seconds: 5),
        maxHorizontalUncertaintyMeters: 0.5,
        maxVerticalUncertaintyMeters: 0.5,
        maxHeadingUncertaintyDegrees: 10,
        tracking: tracking ?? trackingAt(now),
        expectedProvider: expectedProvider,
        expectedSessionId: expectedSessionId,
      );

  group('ARAnchorLifecycle', () {
    test('accepts a fresh, tracked anchor with bounded confidence', () {
      expect(assess(anchor()).isUsable, isTrue);
    });

    test('fails closed when confidence is missing', () {
      final value = ARAnchorLifecycle(
        id: 'anchor',
        provider: 'arcore',
        providerAnchorId: 'native-1',
        sessionId: 'session-a',
        frameId: 'world',
        persistence: ARAnchorPersistenceScope.sessionOnly,
        status: ARAnchorLifecycleStatus.tracking,
        createdAt: now,
        observedAt: now,
      );

      expect(
        assess(value).reason,
        ARAnchorUsabilityReason.confidenceUnavailable,
      );
    });

    test('rejects unknown uncertainty', () {
      final value = anchor(
        confidence: ARSpatialConfidence(
          quality: ARSpatialQuality.good,
          observedAt: now,
          source: 'provider',
          horizontalUncertaintyMeters: 0.1,
          verticalUncertaintyMeters: 0.2,
          isTracking: true,
        ),
      );

      expect(
        assess(value).reason,
        ARAnchorUsabilityReason.uncertaintyUnknown,
      );
    });

    test('rejects uncertainty above use-case thresholds', () {
      final value = anchor(
        confidence: ARSpatialConfidence(
          quality: ARSpatialQuality.good,
          observedAt: now,
          source: 'provider',
          horizontalUncertaintyMeters: 2,
          verticalUncertaintyMeters: 0.2,
          headingUncertaintyDegrees: 2,
          isTracking: true,
        ),
      );

      expect(
        assess(value).reason,
        ARAnchorUsabilityReason.uncertaintyExceeded,
      );
    });

    test('rejects stale confidence and stale tracking frames', () {
      expect(
        assess(
          anchor(confidence: goodConfidence(
            now.subtract(const Duration(minutes: 1)),
          )),
        ).reason,
        ARAnchorUsabilityReason.confidenceStale,
      );

      expect(
        assess(
          anchor(),
          tracking: trackingAt(now.subtract(const Duration(seconds: 10))),
        ).reason,
        ARAnchorUsabilityReason.trackingNotFresh,
      );
    });

    test('rejects stale anchor observations and provider mismatch', () {
      expect(
        assess(
          anchor(observedAt: now.subtract(const Duration(minutes: 2))),
        ).reason,
        ARAnchorUsabilityReason.anchorObservationStale,
      );
      expect(
        assess(
          anchor(),
          tracking: ARTrackingSnapshot(
            phase: ARTrackingPhase.tracking,
            reason: ARTrackingReason.none,
            observedAt: now,
            lastFrameAt: now,
            provider: 'arkit',
          ),
        ).reason,
        ARAnchorUsabilityReason.providerMismatch,
      );
    });

    test('rejects expired, lost and session-mismatched anchors', () {
      expect(
        assess(anchor(expiresAt: now)).reason,
        ARAnchorUsabilityReason.expired,
      );
      expect(
        assess(anchor(status: ARAnchorLifecycleStatus.lost)).reason,
        ARAnchorUsabilityReason.anchorNotActive,
      );
      expect(
        assess(anchor(), expectedSessionId: 'session-b').reason,
        ARAnchorUsabilityReason.sessionMismatch,
      );
    });

    test('checks provider identity and current tracking', () {
      expect(
        assess(anchor(), expectedProvider: 'arkit').reason,
        ARAnchorUsabilityReason.providerMismatch,
      );
      expect(
        assess(
          anchor(),
          tracking: ARTrackingSnapshot(
            phase: ARTrackingPhase.lost,
            reason: ARTrackingReason.sessionInterrupted,
            observedAt: now,
            lastFrameAt: now,
          ),
        ).reason,
        ARAnchorUsabilityReason.notTracking,
      );
    });

    test('round trips provider-scoped identity and confidence', () {
      final original = anchor(
        persistence: ARAnchorPersistenceScope.sharedCloud,
        expiresAt: now.add(const Duration(days: 1)),
      );
      final restored = ARAnchorLifecycle.fromMap(original.toMap());

      expect(restored.id, original.id);
      expect(restored.provider, original.provider);
      expect(restored.providerAnchorId, original.providerAnchorId);
      expect(restored.sessionId, original.sessionId);
      expect(restored.frameId, original.frameId);
      expect(restored.persistence, ARAnchorPersistenceScope.sharedCloud);
      expect(restored.confidence?.source, 'arcore-vps');
      expect(restored.toMap(), original.toMap());
    });

    test('rejects blank identifiers and invalid expiry', () {
      expect(
        () => ARAnchorLifecycle(
          id: ' ',
          provider: 'arcore',
          providerAnchorId: 'native',
          sessionId: 'session',
          frameId: 'world',
          persistence: ARAnchorPersistenceScope.sessionOnly,
          status: ARAnchorLifecycleStatus.candidate,
          createdAt: now,
          observedAt: now,
        ),
        throwsArgumentError,
      );
      // The helper creates the anchor one minute before `now`, so expiry must
      // be strictly later than that instant.
      final createdAt = now.subtract(const Duration(minutes: 1));
      expect(() => anchor(expiresAt: createdAt), throwsArgumentError);
      expect(
        () => anchor(expiresAt: createdAt.subtract(const Duration(seconds: 1))),
        throwsArgumentError,
      );
      expect(
        anchor(expiresAt: createdAt.add(const Duration(seconds: 1))).expiresAt,
        isNotNull,
      );
    });
  });
}
