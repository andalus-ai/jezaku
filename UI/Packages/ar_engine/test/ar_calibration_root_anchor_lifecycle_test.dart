import 'package:ar_engine/ar_engine.dart';
import 'package:flutter_test/flutter_test.dart';

class _Verifier implements ARAsyncCalibrationTrustManifestVerifier {
  @override
  Future<bool> verify({
    required String pinnedRootKeyId,
    required String canonicalPayload,
    required String signature,
  }) async => signature == '$pinnedRootKeyId:$canonicalPayload';
}

void main() {
  final now = DateTime.utc(2026, 12, 31, 12);
  const oldRoot = ARCalibrationRootAnchor(
    keyId: 'root-old',
    publicKeyBase64: 'b2xk',
  );
  const recoveryRoot = ARCalibrationRootAnchor(
    keyId: 'root-recovery',
    publicKeyBase64: 'cmVjb3Zlcnk=',
  );
  const newRoot = ARCalibrationRootAnchor(
    keyId: 'root-new',
    publicKeyBase64: 'bmV3',
  );

  test('rotation requires old-root authorization and new-root proof of possession', () async {
    const store = ARCalibrationRootAnchorStore(
      activeRoot: oldRoot,
      recoveryRoot: recoveryRoot,
    );
    final unsigned = ARCalibrationRootRotationAuthorization(
      generation: 1,
      currentRootKeyId: oldRoot.keyId,
      nextRoot: newRoot,
      activationAt: now.subtract(const Duration(minutes: 1)),
      expiresAt: now.add(const Duration(days: 1)),
      currentRootSignature: '',
      nextRootSignature: '',
    );
    final authorization = ARCalibrationRootRotationAuthorization(
      generation: unsigned.generation,
      currentRootKeyId: unsigned.currentRootKeyId,
      nextRoot: unsigned.nextRoot,
      activationAt: unsigned.activationAt,
      expiresAt: unsigned.expiresAt,
      currentRootSignature: 'root-old:${unsigned.canonicalPayload}',
      nextRootSignature: 'root-new:${unsigned.canonicalPayload}',
    );
    final result = await store.rotate(
      authorization: authorization, now: now, verifier: _Verifier());
    expect(result.isAccepted, isTrue);
    expect(result.nextStore!.activeRoot.keyId, 'root-new');
    expect(store.activeRoot.keyId, 'root-old');
  });

  test('rotation rejects root signature substitution and generation rollback', () async {
    const store = ARCalibrationRootAnchorStore(
      activeRoot: oldRoot, recoveryRoot: recoveryRoot, generation: 4);
    final authorization = ARCalibrationRootRotationAuthorization(
      generation: 4,
      currentRootKeyId: oldRoot.keyId,
      nextRoot: newRoot,
      activationAt: now.subtract(const Duration(minutes: 1)),
      expiresAt: now.add(const Duration(days: 1)),
      currentRootSignature: 'wrong',
      nextRootSignature: 'root-new:any',
    );
    expect((await store.rotate(
      authorization: authorization, now: now, verifier: _Verifier())).decision,
      ARCalibrationRootTransitionDecision.generationRollback);
  });

  test('emergency recovery works without the compromised root signature', () async {
    const store = ARCalibrationRootAnchorStore(
      activeRoot: oldRoot, recoveryRoot: recoveryRoot);
    final unsigned = ARCalibrationRootRecoveryAuthorization(
      generation: 1,
      compromisedRootKeyId: oldRoot.keyId,
      recoveryRootKeyId: recoveryRoot.keyId,
      nextRoot: newRoot,
      activationAt: now.subtract(const Duration(minutes: 1)),
      expiresAt: now.add(const Duration(days: 1)),
      reason: 'offline-root compromise',
      recoveryRootSignature: '',
      nextRootSignature: '',
    );
    final authorization = ARCalibrationRootRecoveryAuthorization(
      generation: unsigned.generation,
      compromisedRootKeyId: unsigned.compromisedRootKeyId,
      recoveryRootKeyId: unsigned.recoveryRootKeyId,
      nextRoot: unsigned.nextRoot,
      activationAt: unsigned.activationAt,
      expiresAt: unsigned.expiresAt,
      reason: unsigned.reason,
      recoveryRootSignature: 'root-recovery:${unsigned.canonicalPayload}',
      nextRootSignature: 'root-new:${unsigned.canonicalPayload}',
    );
    final result = await store.recover(
      authorization: authorization, now: now, verifier: _Verifier());
    expect(result.isAccepted, isTrue);
    expect(result.nextStore!.activeRoot.keyId, 'root-new');
  });

  test('recovery rejects an unpinned recovery authority and expired authorization', () async {
    const store = ARCalibrationRootAnchorStore(
      activeRoot: oldRoot, recoveryRoot: recoveryRoot);
    final authorization = ARCalibrationRootRecoveryAuthorization(
      generation: 1,
      compromisedRootKeyId: oldRoot.keyId,
      recoveryRootKeyId: 'attacker-root',
      nextRoot: newRoot,
      activationAt: now.subtract(const Duration(days: 2)),
      expiresAt: now.subtract(const Duration(days: 1)),
      reason: 'compromise',
      recoveryRootSignature: 'x',
      nextRootSignature: 'y',
    );
    expect((await store.recover(
      authorization: authorization, now: now, verifier: _Verifier())).decision,
      ARCalibrationRootTransitionDecision.wrongRecoveryRoot);
  });
}
