import 'dart:convert';

import 'ar_calibration_trust_roots.dart';
import 'ar_cryptography_ed25519_verifier.dart';

/// Asynchronous offline-root manifest verification. The pinned key bytes are
/// provisioned independently of the manifest and never read from its payload.
abstract interface class ARAsyncCalibrationTrustManifestVerifier {
  Future<bool> verify({
    required String pinnedRootKeyId,
    required String canonicalPayload,
    required String signature,
  });
}

/// Ed25519 implementation for S26b trust manifests.
///
/// [pinnedRootPublicKeyBase64] is an application-pinned key, not a value
/// supplied by the manifest. S25/SPKI and raw-key forms are decoded strictly.
class ARCryptographyCalibrationTrustManifestVerifier
    implements ARAsyncCalibrationTrustManifestVerifier {
  ARCryptographyCalibrationTrustManifestVerifier({
    required this.pinnedRootKeyId,
    required this.pinnedRootPublicKeyBase64,
    ARCryptographyEd25519Verifier? verifier,
  }) : verifier = verifier ?? ARCryptographyEd25519Verifier();

  final String pinnedRootKeyId;
  final String pinnedRootPublicKeyBase64;
  final ARCryptographyEd25519Verifier verifier;

  @override
  Future<bool> verify({
    required String pinnedRootKeyId,
    required String canonicalPayload,
    required String signature,
  }) async {
    if (pinnedRootKeyId.isEmpty || pinnedRootKeyId != this.pinnedRootKeyId) {
      return false;
    }
    final publicKey = ARCryptographyEd25519Verifier.decodeRawPublicKey(
      pinnedRootPublicKeyBase64,
    );
    final signatureBytes = _decodeSignature(signature);
    if (publicKey == null || signatureBytes == null || canonicalPayload.isEmpty) {
      return false;
    }
    return verifier.verifyEd25519(
      publicKey: publicKey,
      message: utf8.encode(canonicalPayload),
      signature: signatureBytes,
    );
  }

  static List<int>? _decodeSignature(String encoded) {
    try {
      final bytes = base64.decode(encoded);
      return bytes.length == 64 ? List<int>.unmodifiable(bytes) : null;
    } on FormatException {
      return null;
    }
  }
}

/// Applies a manifest only after concrete asynchronous root verification.
/// The synchronous S26b API is retained for compatibility; this adapter
/// rechecks the exact payload/signature tuple before the immutable store update.
Future<ARCalibrationTrustRootStore> applyCalibrationTrustManifestVerified({
  required ARCalibrationTrustRootStore current,
  required ARCalibrationTrustManifest manifest,
  required DateTime synchronizedAt,
  required ARAsyncCalibrationTrustManifestVerifier verifier,
}) async {
  if (!manifest.isStructurallyValid ||
      manifest.rootKeyId != current.pinnedRootKeyId ||
      !await verifier.verify(
        pinnedRootKeyId: current.pinnedRootKeyId,
        canonicalPayload: manifest.canonicalPayload,
        signature: manifest.signature,
      )) {
    throw StateError('Trust manifest signature or pinned root is invalid.');
  }
  return current.applyManifest(
    manifest,
    synchronizedAt: synchronizedAt,
    verifier: _VerifiedManifestTuple(
      rootId: current.pinnedRootKeyId,
      payload: manifest.canonicalPayload,
      signature: manifest.signature,
    ),
  );
}

class _VerifiedManifestTuple implements ARCalibrationTrustManifestVerifier {
  const _VerifiedManifestTuple({
    required this.rootId,
    required this.payload,
    required this.signature,
  });

  final String rootId;
  final String payload;
  final String signature;

  @override
  bool verify({
    required String pinnedRootKeyId,
    required String canonicalPayload,
    required String signature,
  }) => pinnedRootKeyId == rootId &&
      canonicalPayload == payload &&
      signature == this.signature;
}
