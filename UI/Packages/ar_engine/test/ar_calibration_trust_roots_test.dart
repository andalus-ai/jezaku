import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _EventVerifier implements ARCalibrationRegistryEventVerifier {
  @override
  bool verify(ARCalibrationRegistrySyncEvent event) => true;
}

class _ManifestVerifier implements ARCalibrationTrustManifestVerifier {
  _ManifestVerifier({this.accept = true});
  final bool accept;

  @override
  bool verify({
    required String pinnedRootKeyId,
    required String canonicalPayload,
    required String signature,
  }) => accept && pinnedRootKeyId == 'offline-root' &&
      canonicalPayload.contains('JEZAKU-CALIBRATION-TRUST-MANIFEST-V1') &&
      signature == 'root-signature';
}

void main() {
  final issued = DateTime.utc(2026, 12, 30, 8);
  final now = DateTime.utc(2026, 12, 30, 9);
  final validFrom = DateTime.utc(2026, 12, 1);
  final validUntil = DateTime.utc(2027, 1, 1);
  final retiredAt = DateTime.utc(2026, 12, 30, 8, 30);

  ARCalibrationSigningKey key({
    String id = 'publisher-2026',
    ARCalibrationSigningKeyPurpose purpose = ARCalibrationSigningKeyPurpose.publisher,
    ARCalibrationSigningKeyStatus status = ARCalibrationSigningKeyStatus.active,
    DateTime? retired,
    DateTime? revoked,
  }) => ARCalibrationSigningKey(
    keyId: id,
    publicKeyBase64: 'MCowBQYDK2VwAyEA-test-key',
    purpose: purpose,
    status: status,
    validFrom: validFrom,
    validUntil: validUntil,
    retiredAt: retired,
    revokedAt: revoked,
  );

  ARCalibrationTrustManifest manifest({
    int generation = 1,
    List<ARCalibrationSigningKey>? keys,
    DateTime? manifestIssued,
  }) => ARCalibrationTrustManifest(
    generation: generation,
    issuedAt: manifestIssued ?? issued,
    expiresAt: DateTime.utc(2027, 1, 2),
    rootKeyId: 'offline-root',
    signature: 'root-signature',
    keys: keys ?? [key()],
  );

  ARCalibrationTrustRootStore store({
    List<ARCalibrationSigningKey>? keys,
    int generation = 1,
    bool accept = true,
  }) => ARCalibrationTrustRootStore(pinnedRootKeyId: 'offline-root').applyManifest(
    manifest(generation: generation, keys: keys),
    synchronizedAt: issued,
    verifier: _ManifestVerifier(accept: accept),
  );

  test('accepts a root-signed manifest and deterministic key ordering', () {
    final input = manifest(keys: [
      key(id: 'z-publisher'),
      key(id: 'a-reviewer', purpose: ARCalibrationSigningKeyPurpose.reviewer),
    ]);
    final reordered = manifest(keys: [
      key(id: 'a-reviewer', purpose: ARCalibrationSigningKeyPurpose.reviewer),
      key(id: 'z-publisher'),
    ]);
    expect(input.canonicalPayload, reordered.canonicalPayload);
    expect(store(keys: input.keys).generation, 1);
  });

  test('rejects invalid signature, duplicate IDs and generation rollback', () {
    final initial = ARCalibrationTrustRootStore(pinnedRootKeyId: 'offline-root');
    expect(() => initial.applyManifest(
      manifest(), synchronizedAt: issued,
      verifier: _ManifestVerifier(accept: false),
    ), throwsStateError);
    expect(() => initial.applyManifest(
      manifest(keys: [key(), key()]), synchronizedAt: issued,
      verifier: _ManifestVerifier(),
    ), throwsStateError);
    final current = store();
    expect(() => current.applyManifest(
      manifest(generation: 1), synchronizedAt: now,
      verifier: _ManifestVerifier(),
    ), throwsStateError);
  });

  test('accepts active key only within its validity window and purpose', () {
    final trust = store();
    expect(trust.evaluate(
      keyId: 'publisher-2026',
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      signedAt: DateTime.utc(2026, 12, 20), now: now,
      maximumManifestAge: const Duration(days: 2),
    ), ARCalibrationSigningKeyDecision.trusted);
    expect(trust.evaluate(
      keyId: 'publisher-2026',
      purpose: ARCalibrationSigningKeyPurpose.reviewer,
      signedAt: DateTime.utc(2026, 12, 20), now: now,
      maximumManifestAge: const Duration(days: 2),
    ), ARCalibrationSigningKeyDecision.wrongPurpose);
    expect(trust.evaluate(
      keyId: 'missing',
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      signedAt: DateTime.utc(2026, 12, 20), now: now,
      maximumManifestAge: const Duration(days: 2),
    ), ARCalibrationSigningKeyDecision.unknownKey);
  });

  test('retiring key accepts only signatures created before retirement cutoff', () {
    final trust = store(keys: [key(
      status: ARCalibrationSigningKeyStatus.retiring,
      retired: retiredAt,
    )]);
    expect(trust.evaluate(
      keyId: 'publisher-2026',
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      signedAt: retiredAt.subtract(const Duration(seconds: 1)), now: now,
      maximumManifestAge: const Duration(days: 2),
    ), ARCalibrationSigningKeyDecision.trusted);
    expect(trust.evaluate(
      keyId: 'publisher-2026',
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      signedAt: retiredAt, now: now,
      maximumManifestAge: const Duration(days: 2),
    ), ARCalibrationSigningKeyDecision.retiredForNewSignatures);
  });

  test('compromise revocation overrides any overlap and rejects all signatures', () {
    final trust = store(keys: [key(
      status: ARCalibrationSigningKeyStatus.revoked,
      revoked: now,
    )]);
    expect(trust.evaluate(
      keyId: 'publisher-2026',
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      signedAt: DateTime.utc(2026, 12, 10), now: now,
      maximumManifestAge: const Duration(days: 2),
    ), ARCalibrationSigningKeyDecision.revoked);
  });

  test('fails closed for stale manifests and clock rollback', () {
    final trust = store();
    expect(trust.evaluate(
      keyId: 'publisher-2026',
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      signedAt: issued, now: now,
      maximumManifestAge: const Duration(minutes: 5),
    ), ARCalibrationSigningKeyDecision.manifestStale);
    expect(trust.evaluate(
      keyId: 'publisher-2026',
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      signedAt: now, now: issued,
      maximumManifestAge: const Duration(days: 2),
    ), ARCalibrationSigningKeyDecision.clockInvalid);
  });


  test('trust-aware event verifier blocks a compromised publisher key', () {
    final compromised = store(keys: [key(
      status: ARCalibrationSigningKeyStatus.revoked,
      revoked: now,
    )]);
    final event = ARCalibrationRegistrySyncEvent(
      sequence: 1,
      eventId: 'event-1',
      profileId: 'rear-camera',
      version: 1,
      action: ARCalibrationRegistrySyncAction.revoked,
      actorId: 'security-service',
      occurredAt: issued,
      reason: 'compromise',
      evidenceDigest: List.filled(64, 'a').join(),
      signingKeyId: 'publisher-2026',
      signature: 'valid-but-compromised-signature',
    );
    final verifier = ARCalibrationTrustAwareRegistryEventVerifier(
      trustRoots: compromised,
      cryptographicVerifier: _EventVerifier(),
      now: () => now,
      maximumManifestAge: const Duration(days: 2),
    );
    expect(verifier.verify(event), isFalse);
  });

  test('rejects manifests issued before the currently accepted generation', () {
    final current = store(generation: 2);
    expect(() => current.applyManifest(
      manifest(generation: 3, manifestIssued: issued.subtract(const Duration(days: 1))),
      synchronizedAt: now,
      verifier: _ManifestVerifier(),
    ), throwsStateError);
  });
}


  test('rejects newline injection in trust-manifest fields', () {
    final injected = ARCalibrationSigningKey(
      keyId: 'publisher\nsecond-row',
      publicKeyBase64: 'cHVi',
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      status: ARCalibrationSigningKeyStatus.active,
      validFrom: issued,
      validUntil: now,
    );
    expect(injected.isStructurallyValid, isFalse);
  });
