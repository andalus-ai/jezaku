import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _Verifier implements ARCalibrationRegistryEventVerifier {
  _Verifier({this.accept = true});
  final bool accept;
  @override
  bool verify(ARCalibrationRegistrySyncEvent event) => accept;
}

void main() {
  final synchronizedAt = DateTime.utc(2026, 12, 29, 10);
  final digest = List.filled(64, 'a').join();

  ARCalibrationRegistrySyncEvent event({
    int sequence = 7,
    ARCalibrationRegistrySyncAction action = ARCalibrationRegistrySyncAction.revoked,
    String? eventDigest,
  }) => ARCalibrationRegistrySyncEvent(
    sequence: sequence,
    eventId: 'event-$sequence',
    profileId: 'rear-camera',
    version: 3,
    action: action,
    actorId: 'security-service',
    occurredAt: synchronizedAt,
    reason: action == ARCalibrationRegistrySyncAction.revoked ? 'profile withdrawn' : null,
    evidenceDigest: eventDigest ?? digest,
    signingKeyId: 'publisher-2026',
    signature: 'base64-signature',
  );

  test('applies an ordered page and accepts non-contiguous database sequences', () {
    final ledger = ARCalibrationRevocationLedger().applyPage(
      ARCalibrationRegistrySyncPage(
        nextCursor: 7,
        highWatermark: 7,
        hasMore: false,
        events: [event(sequence: 3, action: ARCalibrationRegistrySyncAction.published),
          event(sequence: 7)],
      ),
      synchronizedAt: synchronizedAt,
      verifier: _Verifier(),
    );
    expect(ledger.cursor, 7);
    expect(ledger.tombstones, contains('rear-camera#3'));
  });

  test('rejects bad signatures without advancing the cursor', () {
    final initial = ARCalibrationRevocationLedger();
    expect(() => initial.applyPage(
      ARCalibrationRegistrySyncPage(
        nextCursor: 7, highWatermark: 7, hasMore: false, events: [event()],
      ),
      synchronizedAt: synchronizedAt,
      verifier: _Verifier(accept: false),
    ), throwsStateError);
    expect(initial.cursor, 0);
    expect(initial.tombstones, isEmpty);
  });

  test('revoked profile is rejected and digest is bound to tombstone', () {
    final ledger = ARCalibrationRevocationLedger().applyPage(
      ARCalibrationRegistrySyncPage(
        nextCursor: 7, highWatermark: 7, hasMore: false, events: [event()],
      ),
      synchronizedAt: synchronizedAt,
      verifier: _Verifier(),
    );
    expect(ledger.evaluate(
      profileId: 'rear-camera', version: 3, evidenceDigest: digest,
      now: synchronizedAt.add(const Duration(minutes: 1)),
      maximumOfflineAge: const Duration(hours: 1),
    ), ARCalibrationTrustDecision.revoked);
    expect(ledger.evaluate(
      profileId: 'rear-camera', version: 3, evidenceDigest: List.filled(64, 'b').join(),
      now: synchronizedAt.add(const Duration(minutes: 1)),
      maximumOfflineAge: const Duration(hours: 1),
    ), ARCalibrationTrustDecision.evidenceDigestMismatch);
  });

  test('fails closed when synchronization is absent or too old', () {
    expect(ARCalibrationRevocationLedger().evaluate(
      profileId: 'rear-camera', version: 3, evidenceDigest: digest,
      now: synchronizedAt, maximumOfflineAge: const Duration(minutes: 5),
    ), ARCalibrationTrustDecision.synchronizationStale);
    final ledger = ARCalibrationRevocationLedger().applyPage(
      ARCalibrationRegistrySyncPage(
        nextCursor: 0, highWatermark: 0, hasMore: false, events: const [],
      ),
      synchronizedAt: synchronizedAt,
      verifier: _Verifier(),
    );
    expect(ledger.evaluate(
      profileId: 'rear-camera', version: 3, evidenceDigest: digest,
      now: synchronizedAt.add(const Duration(minutes: 6)),
      maximumOfflineAge: const Duration(minutes: 5),
    ), ARCalibrationTrustDecision.synchronizationStale);
  });

  test('rejects clock rollback and cursor regression', () {
    final ledger = ARCalibrationRevocationLedger().applyPage(
      ARCalibrationRegistrySyncPage(
        nextCursor: 0, highWatermark: 0, hasMore: false, events: const [],
      ),
      synchronizedAt: synchronizedAt,
      verifier: _Verifier(),
    );
    expect(ledger.evaluate(
      profileId: 'rear-camera', version: 3, evidenceDigest: digest,
      now: synchronizedAt.subtract(const Duration(seconds: 1)),
      maximumOfflineAge: const Duration(hours: 1),
    ), ARCalibrationTrustDecision.clockInvalid);
    expect(() => ledger.applyPage(
      ARCalibrationRegistrySyncPage(
        nextCursor: 0, highWatermark: 0, hasMore: false, events: const [],
      ),
      synchronizedAt: synchronizedAt.subtract(const Duration(seconds: 1)),
      verifier: _Verifier(),
    ), throwsStateError);
  });
}
