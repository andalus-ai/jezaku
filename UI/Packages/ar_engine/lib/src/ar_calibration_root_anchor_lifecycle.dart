import 'dart:convert';

import 'ar_cryptography_ed25519_verifier.dart';

/// Immutable offline root anchor. Its key material must be provisioned and
/// persisted by the host outside remotely delivered trust manifests.
class ARCalibrationRootAnchor {
  const ARCalibrationRootAnchor({
    required this.keyId,
    required this.publicKeyBase64,
  });

  final String keyId;
  final String publicKeyBase64;

  bool get isStructurallyValid =>
      keyId.trim().isNotEmpty &&
      keyId == keyId.trim() &&
      !keyId.contains('|') &&
      !keyId.contains('\n') &&
      !keyId.contains('\r') &&
      publicKeyBase64.trim().isNotEmpty &&
      !publicKeyBase64.contains('|') &&
      !publicKeyBase64.contains('\n') &&
      !publicKeyBase64.contains('\r');
}

/// Verifies signatures against the public key bytes belonging to each exact
/// root anchor. A single verifier instance can therefore validate old, new
/// and recovery roots without conflating their identities.
abstract interface class ARCalibrationRootSignatureVerifier {
  Future<bool> verify({
    required ARCalibrationRootAnchor root,
    required String canonicalPayload,
    required String signature,
  });
}

class ARCryptographyCalibrationRootSignatureVerifier
    implements ARCalibrationRootSignatureVerifier {
  ARCryptographyCalibrationRootSignatureVerifier({
    ARCryptographyEd25519Verifier? verifier,
  }) : verifier = verifier ?? ARCryptographyEd25519Verifier();

  final ARCryptographyEd25519Verifier verifier;

  @override
  Future<bool> verify({
    required ARCalibrationRootAnchor root,
    required String canonicalPayload,
    required String signature,
  }) async {
    final publicKey = ARCryptographyEd25519Verifier.decodeRawPublicKey(
      root.publicKeyBase64,
    );
    if (!root.isStructurallyValid || publicKey == null) return false;
    try {
      final signatureBytes = base64.decode(signature);
      if (signatureBytes.length != 64) return false;
      return verifier.verifyEd25519(
        publicKey: publicKey,
        message: utf8.encode(canonicalPayload),
        signature: signatureBytes,
      );
    } on FormatException {
      return false;
    }
  }
}

/// Root rotation requires signatures from both the currently pinned root and
/// the proposed new root (proof of possession). The same canonical payload is
/// signed by both keys.
class ARCalibrationRootRotationAuthorization {
  const ARCalibrationRootRotationAuthorization({
    required this.generation,
    required this.currentRootKeyId,
    required this.nextRoot,
    required this.activationAt,
    required this.expiresAt,
    required this.currentRootSignature,
    required this.nextRootSignature,
  });

  final int generation;
  final String currentRootKeyId;
  final ARCalibrationRootAnchor nextRoot;
  final DateTime activationAt;
  final DateTime expiresAt;
  final String currentRootSignature;
  final String nextRootSignature;

  String get canonicalPayload => [
    'JEZAKU-CALIBRATION-ROOT-ROTATION-V1',
    generation.toString(),
    currentRootKeyId,
    nextRoot.keyId,
    nextRoot.publicKeyBase64,
    activationAt.toIso8601String(),
    expiresAt.toIso8601String(),
  ].join('\n');

  bool get isStructurallyValid =>
      generation > 0 &&
      currentRootKeyId.trim().isNotEmpty &&
      currentRootKeyId == currentRootKeyId.trim() &&
      !currentRootKeyId.contains('|') &&
      nextRoot.isStructurallyValid &&
      currentRootKeyKeyDifferent &&
      activationAt.isUtc &&
      expiresAt.isUtc &&
      activationAt.isBefore(expiresAt) &&
      currentRootSignature.isNotEmpty &&
      nextRootSignature.isNotEmpty;

  bool get currentRootKeyKeyDifferent => currentRootKeyId != nextRoot.keyId;
}

/// Emergency recovery is authorized by a separately pinned recovery root,
/// not by the potentially compromised current root. The replacement root also
/// signs the payload to prove possession of its private key.
class ARCalibrationRootRecoveryAuthorization {
  const ARCalibrationRootRecoveryAuthorization({
    required this.generation,
    required this.compromisedRootKeyId,
    required this.recoveryRootKeyId,
    required this.nextRoot,
    required this.activationAt,
    required this.expiresAt,
    required this.reason,
    required this.recoveryRootSignature,
    required this.nextRootSignature,
  });

  final int generation;
  final String compromisedRootKeyId;
  final String recoveryRootKeyId;
  final ARCalibrationRootAnchor nextRoot;
  final DateTime activationAt;
  final DateTime expiresAt;
  final String reason;
  final String recoveryRootSignature;
  final String nextRootSignature;

  String get canonicalPayload => [
    'JEZAKU-CALIBRATION-ROOT-RECOVERY-V1',
    generation.toString(),
    compromisedRootKeyId,
    recoveryRootKeyId,
    nextRoot.keyId,
    nextRoot.publicKeyBase64,
    activationAt.toIso8601String(),
    expiresAt.toIso8601String(),
    reason,
  ].join('\n');

  bool get isStructurallyValid =>
      generation > 0 &&
      compromisedRootKeyId.trim().isNotEmpty &&
      recoveryRootKeyId.trim().isNotEmpty &&
      compromisedRootKeyId != recoveryRootKeyId &&
      nextRoot.isStructurallyValid &&
      compromisedRootKeyId != nextRoot.keyId &&
      recoveryRootKeyId != nextRoot.keyId &&
      reason.trim().isNotEmpty &&
      !reason.contains('|') &&
      !reason.contains('\n') &&
      !reason.contains('\r') &&
      activationAt.isUtc &&
      expiresAt.isUtc &&
      activationAt.isBefore(expiresAt) &&
      recoveryRootSignature.isNotEmpty &&
      nextRootSignature.isNotEmpty;
}

enum ARCalibrationRootTransitionDecision {
  accepted,
  invalidStructure,
  generationRollback,
  wrongCurrentRoot,
  notYetActive,
  expired,
  invalidCurrentSignature,
  invalidNextSignature,
  invalidRecoverySignature,
  wrongRecoveryRoot,
  invalidClock,
}

/// Stores the active root and the independently pinned emergency recovery
/// root. Transitions return new immutable instances; hosts must atomically
/// persist the returned state with their manifest generation and revocation
/// cursor before making it active.
class ARCalibrationRootAnchorStore {
  const ARCalibrationRootAnchorStore({
    required this.activeRoot,
    required this.recoveryRoot,
    this.generation = 0,
  });

  final ARCalibrationRootAnchor activeRoot;
  final ARCalibrationRootAnchor recoveryRoot;
  final int generation;

  Future<ARCalibrationRootTransitionResult> rotate({
    required ARCalibrationRootRotationAuthorization authorization,
    required DateTime now,
    required ARCalibrationRootSignatureVerifier verifier,
  }) async {
    if (!authorization.isStructurallyValid ||
        !activeRoot.isStructurallyValid ||
        !recoveryRoot.isStructurallyValid ||
        generation < 0 || activeRoot.keyId == recoveryRoot.keyId) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.invalidStructure);
    }
    if (!now.isUtc || !authorization.activationAt.isUtc) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.invalidClock);
    }
    if (authorization.generation <= generation) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.generationRollback);
    }
    if (authorization.currentRootKeyId != activeRoot.keyId) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.wrongCurrentRoot);
    }
    if (now.isBefore(authorization.activationAt)) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.notYetActive);
    }
    if (!now.isBefore(authorization.expiresAt)) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.expired);
    }
    final payload = authorization.canonicalPayload;
    if (!await verifier.verify(
      root: activeRoot,
      canonicalPayload: payload,
      signature: authorization.currentRootSignature,
    )) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.invalidCurrentSignature);
    }
    if (!await _verifyNext(
      authorization.nextRoot, payload, authorization.nextRootSignature, verifier)) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.invalidNextSignature);
    }
    return ARCalibrationRootTransitionResult(
      decision: ARCalibrationRootTransitionDecision.accepted,
      nextStore: ARCalibrationRootAnchorStore(
        activeRoot: authorization.nextRoot,
        recoveryRoot: recoveryRoot,
        generation: authorization.generation,
      ),
    );
  }

  Future<ARCalibrationRootTransitionResult> recover({
    required ARCalibrationRootRecoveryAuthorization authorization,
    required DateTime now,
    required ARCalibrationRootSignatureVerifier verifier,
  }) async {
    if (!authorization.isStructurallyValid ||
        !activeRoot.isStructurallyValid ||
        !recoveryRoot.isStructurallyValid) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.invalidStructure);
    }
    if (!now.isUtc) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.invalidClock);
    }
    if (authorization.generation <= generation) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.generationRollback);
    }
    if (authorization.compromisedRootKeyId != activeRoot.keyId ||
        authorization.recoveryRootKeyId != recoveryRoot.keyId) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.wrongRecoveryRoot);
    }
    if (now.isBefore(authorization.activationAt)) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.notYetActive);
    }
    if (!now.isBefore(authorization.expiresAt)) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.expired);
    }
    final payload = authorization.canonicalPayload;
    if (!await verifier.verify(
      root: recoveryRoot,
      canonicalPayload: payload,
      signature: authorization.recoveryRootSignature,
    )) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.invalidRecoverySignature);
    }
    if (!await _verifyNext(
      authorization.nextRoot, payload, authorization.nextRootSignature, verifier)) {
      return const ARCalibrationRootTransitionResult(
        decision: ARCalibrationRootTransitionDecision.invalidNextSignature);
    }
    return ARCalibrationRootTransitionResult(
      decision: ARCalibrationRootTransitionDecision.accepted,
      nextStore: ARCalibrationRootAnchorStore(
        activeRoot: authorization.nextRoot,
        recoveryRoot: recoveryRoot,
        generation: authorization.generation,
      ),
    );
  }

  Future<bool> _verifyNext(
    ARCalibrationRootAnchor next,
    String payload,
    String signature,
    ARCalibrationRootSignatureVerifier verifier,
  ) => verifier.verify(
    root: next,
    canonicalPayload: payload,
    signature: signature,
  );
}

class ARCalibrationRootTransitionResult {
  const ARCalibrationRootTransitionResult({
    required this.decision,
    this.nextStore,
  });

  final ARCalibrationRootTransitionDecision decision;
  final ARCalibrationRootAnchorStore? nextStore;

  bool get isAccepted =>
      decision == ARCalibrationRootTransitionDecision.accepted &&
      nextStore != null;
}
