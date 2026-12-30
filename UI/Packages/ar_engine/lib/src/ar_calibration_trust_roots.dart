import 'ar_calibration_revocation_ledger.dart';

/// Signed publisher/reviewer trust-key lifecycle for calibration packages.
///
/// The host supplies an Ed25519 manifest verifier backed by an independently
/// pinned offline root. Root-anchor bootstrap/rotation is intentionally
/// outside this manifest to avoid a manifest authorizing its own signer.
enum ARCalibrationSigningKeyPurpose { publisher, reviewer }

enum ARCalibrationSigningKeyStatus { active, retiring, revoked }

enum ARCalibrationSigningKeyDecision {
  trusted,
  unknownKey,
  wrongPurpose,
  revoked,
  notYetValid,
  expired,
  retiredForNewSignatures,
  manifestStale,
  clockInvalid,
}

class ARCalibrationSigningKey {
  const ARCalibrationSigningKey({
    required this.keyId,
    required this.publicKeyBase64,
    required this.purpose,
    required this.status,
    required this.validFrom,
    required this.validUntil,
    this.retiredAt,
    this.revokedAt,
  });

  final String keyId;
  final String publicKeyBase64;
  final ARCalibrationSigningKeyPurpose purpose;
  final ARCalibrationSigningKeyStatus status;
  final DateTime validFrom;
  final DateTime validUntil;
  final DateTime? retiredAt;
  final DateTime? revokedAt;

  bool get isStructurallyValid =>
      keyId.trim().isNotEmpty &&
      keyId == keyId.trim() &&
      !keyId.contains('|') && !keyId.contains('\\n') && !keyId.contains('\\r') &&
      publicKeyBase64.trim().isNotEmpty &&
      !publicKeyBase64.contains('|') && !publicKeyBase64.contains('\\n') && !publicKeyBase64.contains('\\r') &&
      validFrom.isUtc &&
      validUntil.isUtc &&
      validFrom.isBefore(validUntil) &&
      (status != ARCalibrationSigningKeyStatus.retiring ||
          (retiredAt != null && retiredAt!.isUtc &&
              !retiredAt!.isBefore(validFrom) &&
              !retiredAt!.isAfter(validUntil))) &&
      (status != ARCalibrationSigningKeyStatus.revoked ||
          (revokedAt != null && revokedAt!.isUtc));
}

class ARCalibrationTrustManifest {
  ARCalibrationTrustManifest({
    required this.generation,
    required this.issuedAt,
    required this.expiresAt,
    required this.rootKeyId,
    required this.signature,
    required List<ARCalibrationSigningKey> keys,
  }) : keys = List.unmodifiable(keys);

  final int generation;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final String rootKeyId;
  final String signature;
  final List<ARCalibrationSigningKey> keys;

  bool get isStructurallyValid {
    if (generation < 1 ||
        !issuedAt.isUtc ||
        !expiresAt.isUtc ||
        !issuedAt.isBefore(expiresAt) ||
        rootKeyId.trim().isEmpty ||
        rootKeyId != rootKeyId.trim() || rootKeyId.contains('|') ||
        rootKeyId.contains('\\n') || rootKeyId.contains('\\r') ||
        signature.trim().isEmpty ||
        keys.isEmpty ||
        keys.any((key) => !key.isStructurallyValid)) {
      return false;
    }
    final ids = keys.map((key) => key.keyId).toSet();
    return ids.length == keys.length;
  }

  /// Stable, versioned signing representation. The signature field itself is
  /// excluded. Timestamps use UTC ISO-8601 and keys are sorted by key ID.
  String get canonicalPayload {
    final sorted = [...keys]..sort((a, b) => a.keyId.compareTo(b.keyId));
    final rows = sorted.map((key) => [
      key.keyId,
      key.publicKeyBase64,
      key.purpose.name,
      key.status.name,
      key.validFrom.toIso8601String(),
      key.validUntil.toIso8601String(),
      key.retiredAt?.toIso8601String() ?? '',
      key.revokedAt?.toIso8601String() ?? '',
    ].join('|'));
    return [
      'JEZAKU-CALIBRATION-TRUST-MANIFEST-V1',
      generation.toString(),
      issuedAt.toIso8601String(),
      expiresAt.toIso8601String(),
      rootKeyId,
      ...rows,
    ].join('\n');
  }
}

/// Verifies the canonical manifest payload using the externally pinned root.
abstract interface class ARCalibrationTrustManifestVerifier {
  bool verify({
    required String pinnedRootKeyId,
    required String canonicalPayload,
    required String signature,
  });
}

class ARCalibrationTrustRootStore {
  ARCalibrationTrustRootStore({
    required this.pinnedRootKeyId,
    this.generation = 0,
    this.manifestIssuedAt,
    this.manifestExpiresAt,
    this.manifestSynchronizedAt,
    Map<String, ARCalibrationSigningKey> keys = const {},
  }) : keys = Map.unmodifiable(keys) {
    if (pinnedRootKeyId.trim().isEmpty || generation < 0) {
      throw ArgumentError('A pinned root key and non-negative generation are required.');
    }
  }

  final String pinnedRootKeyId;
  final int generation;
  final DateTime? manifestIssuedAt;
  final DateTime? manifestExpiresAt;
  final DateTime? manifestSynchronizedAt;
  final Map<String, ARCalibrationSigningKey> keys;

  ARCalibrationTrustRootStore applyManifest(
    ARCalibrationTrustManifest manifest, {
    required DateTime synchronizedAt,
    required ARCalibrationTrustManifestVerifier verifier,
  }) {
    if (!manifest.isStructurallyValid ||
        manifest.rootKeyId != pinnedRootKeyId ||
        manifest.generation <= generation ||
        !synchronizedAt.isUtc ||
        synchronizedAt.isBefore(manifest.issuedAt) ||
        !synchronizedAt.isBefore(manifest.expiresAt) ||
        (manifestSynchronizedAt != null &&
            synchronizedAt.isBefore(manifestSynchronizedAt!)) ||
        (manifestIssuedAt != null &&
            manifest.issuedAt.isBefore(manifestIssuedAt!))) {
      throw StateError('Trust manifest structure, generation or time is invalid.');
    }
    if (!verifier.verify(
      pinnedRootKeyId: pinnedRootKeyId,
      canonicalPayload: manifest.canonicalPayload,
      signature: manifest.signature,
    )) {
      throw StateError('Trust manifest signature is not trusted.');
    }
    return ARCalibrationTrustRootStore(
      pinnedRootKeyId: pinnedRootKeyId,
      generation: manifest.generation,
      manifestIssuedAt: manifest.issuedAt,
      manifestExpiresAt: manifest.expiresAt,
      manifestSynchronizedAt: synchronizedAt,
      keys: {for (final key in manifest.keys) key.keyId: key},
    );
  }

  ARCalibrationSigningKeyDecision evaluate({
    required String keyId,
    required ARCalibrationSigningKeyPurpose purpose,
    required DateTime signedAt,
    required DateTime now,
    required Duration maximumManifestAge,
  }) {
    if (now.isUtc == false || signedAt.isUtc == false ||
        (manifestSynchronizedAt != null && !manifestSynchronizedAt!.isUtc) ||
        now.isBefore(signedAt) ||
        (manifestSynchronizedAt != null && now.isBefore(manifestSynchronizedAt!))) {
      return ARCalibrationSigningKeyDecision.clockInvalid;
    }
    if (maximumManifestAge <= Duration.zero ||
        manifestSynchronizedAt == null ||
        manifestExpiresAt == null ||
        !now.isBefore(manifestExpiresAt!) ||
        now.difference(manifestSynchronizedAt!) > maximumManifestAge) {
      return ARCalibrationSigningKeyDecision.manifestStale;
    }
    final key = keys[keyId];
    if (key == null) return ARCalibrationSigningKeyDecision.unknownKey;
    if (key.purpose != purpose) return ARCalibrationSigningKeyDecision.wrongPurpose;
    if (key.status == ARCalibrationSigningKeyStatus.revoked) {
      return ARCalibrationSigningKeyDecision.revoked;
    }
    if (signedAt.isBefore(key.validFrom)) {
      return ARCalibrationSigningKeyDecision.notYetValid;
    }
    if (!signedAt.isBefore(key.validUntil)) {
      return ARCalibrationSigningKeyDecision.expired;
    }
    if (key.status == ARCalibrationSigningKeyStatus.retiring &&
        (key.retiredAt == null || !signedAt.isBefore(key.retiredAt!))) {
      return ARCalibrationSigningKeyDecision.retiredForNewSignatures;
    }
    return ARCalibrationSigningKeyDecision.trusted;
  }
}

/// Composes key-lifecycle policy with the host's actual Ed25519 event verifier.
/// This prevents a cryptographically valid signature from a retired or
/// compromised publisher key from advancing the revocation cursor.
class ARCalibrationTrustAwareRegistryEventVerifier
    implements ARCalibrationRegistryEventVerifier {
  ARCalibrationTrustAwareRegistryEventVerifier({
    required this.trustRoots,
    required this.cryptographicVerifier,
    required this.now,
    required this.maximumManifestAge,
  });

  final ARCalibrationTrustRootStore trustRoots;
  final ARCalibrationRegistryEventVerifier cryptographicVerifier;
  final DateTime Function() now;
  final Duration maximumManifestAge;

  @override
  bool verify(ARCalibrationRegistrySyncEvent event) {
    final decision = trustRoots.evaluate(
      keyId: event.signingKeyId,
      purpose: ARCalibrationSigningKeyPurpose.publisher,
      signedAt: event.occurredAt,
      now: now(),
      maximumManifestAge: maximumManifestAge,
    );
    return decision == ARCalibrationSigningKeyDecision.trusted &&
        cryptographicVerifier.verify(event);
  }
}
