import 'dart:convert';
import 'ar_calibration_profile_registry.dart';
import 'ar_calibration_trust_runtime.dart';
import 'ar_calibration_trust_roots.dart';

abstract interface class ARCalibrationPackageSignatureVerifier {
  Future<bool> verifyEd25519({required List<int> publicKey, required List<int> message, required List<int> signature});
}

class ARCalibrationProfileTrustProof {
  const ARCalibrationProfileTrustProof({required this.publisherKeyId, required this.publisherSignedAt, required this.publisherSignatureBase64, required this.reviewerKeyId, required this.reviewerSignatureBase64, required this.reviewerAttestationPayload});
  final String publisherKeyId;
  final DateTime publisherSignedAt;
  final String publisherSignatureBase64;
  final String reviewerKeyId;
  final String reviewerSignatureBase64;
  final String reviewerAttestationPayload;
}

enum ARCalibrationProfileTrustFailure { none, profileNotResolved, proofMissing, malformedProof, publisherKeyUntrusted, reviewerKeyUntrusted, publisherSignatureInvalid, reviewerSignatureInvalid, revocationRejected }

class ARTrustedCalibrationResolution {
  const ARTrustedCalibrationResolution._(this.profile, this.failure);
  const ARTrustedCalibrationResolution.success(ARResolvedCalibrationProfile value) : this._(value, ARCalibrationProfileTrustFailure.none);
  const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure value) : this._(null, value);
  final ARResolvedCalibrationProfile? profile;
  final ARCalibrationProfileTrustFailure failure;
  bool get isTrusted => profile != null && failure == ARCalibrationProfileTrustFailure.none;
}

/// Fail-closed decorator. Proofs must be associated with one immutable profile version.
class ARTrustedCalibrationProfileResolver {
  ARTrustedCalibrationProfileResolver({required this.registry, required this.trustRuntime, required this.signatureVerifier, required this.proofFor, required this.now, this.maximumManifestAge = const Duration(days: 30), this.maximumRevocationOfflineAge = const Duration(hours: 24)});
  final ARCalibrationProfileRegistry registry;
  final ARCalibrationTrustRuntime trustRuntime;
  final ARCalibrationPackageSignatureVerifier signatureVerifier;
  final ARCalibrationProfileTrustProof? Function(String profileId, int version) proofFor;
  final DateTime Function() now;
  final Duration maximumManifestAge;
  final Duration maximumRevocationOfflineAge;

  Future<ARTrustedCalibrationResolution> resolve(ARCalibrationResolutionRequest request) async {
    final resolved = registry.resolve(request);
    final profile = resolved.profile;
    if (profile == null) return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.profileNotResolved);
    if (!trustRuntime.isRestored) return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.revocationRejected);
    final proof = proofFor(profile.profileId, profile.version);
    if (proof == null) return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.proofMissing);
    final publisherKey = trustRuntime.snapshot.trustRoots.keys[proof.publisherKeyId];
    final reviewerKey = trustRuntime.snapshot.trustRoots.keys[proof.reviewerKeyId];
    final publisherSignature = _decode64(proof.publisherSignatureBase64, 64);
    final reviewerSignature = _decode64(proof.reviewerSignatureBase64, 64);
    final digest = _decodeHex(profile.evidenceDigest);
    if (publisherKey == null || reviewerKey == null || publisherSignature == null || reviewerSignature == null || digest == null || proof.reviewerAttestationPayload.isEmpty || !proof.publisherSignedAt.isUtc) {
      return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.malformedProof);
    }
    final instant = now();
    final roots = trustRuntime.snapshot.trustRoots;
    if (roots.evaluate(keyId: proof.publisherKeyId, purpose: ARCalibrationSigningKeyPurpose.publisher, signedAt: proof.publisherSignedAt, now: instant, maximumManifestAge: maximumManifestAge) != ARCalibrationSigningKeyDecision.trusted) return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.publisherKeyUntrusted);
    if (roots.evaluate(keyId: proof.reviewerKeyId, purpose: ARCalibrationSigningKeyPurpose.reviewer, signedAt: profile.review.reviewedAt!, now: instant, maximumManifestAge: maximumManifestAge) != ARCalibrationSigningKeyDecision.trusted) return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.reviewerKeyUntrusted);
    final publisherBytes = _decodeEd25519PublicKey(publisherKey.publicKeyBase64);
    final reviewerBytes = _decodeEd25519PublicKey(reviewerKey.publicKeyBase64);
    if (publisherBytes == null || reviewerBytes == null) return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.malformedProof);
    if (!await signatureVerifier.verifyEd25519(publicKey: publisherBytes, message: digest, signature: publisherSignature)) return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.publisherSignatureInvalid);
    if (!signatureVerifier.verifyEd25519(publicKey: reviewerBytes, message: utf8.encode(proof.reviewerAttestationPayload), signature: reviewerSignature)) return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.reviewerSignatureInvalid);
    if (trustRuntime.evaluateProfile(profileId: profile.profileId, version: profile.version, evidenceDigest: profile.evidenceDigest, now: instant, maximumOfflineAge: maximumRevocationOfflineAge) != ARCalibrationTrustDecision.trusted) return const ARTrustedCalibrationResolution.failure(ARCalibrationProfileTrustFailure.revocationRejected);
    return ARTrustedCalibrationResolution.success(profile);
  }

  static List<int>? _decodeEd25519PublicKey(String value) {
    // S25 trust roots are Base64(X.509 SubjectPublicKeyInfo). The DER
    // algorithm identifier is fixed for Ed25519; accept raw 32-byte keys too.
    const spkiPrefix = [0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00];
    try {
      final bytes = base64.decode(value);
      if (bytes.length == 32) return List<int>.unmodifiable(bytes);
      if (bytes.length == 44 && List.generate(12, (i) => bytes[i] == spkiPrefix[i]).every((v) => v)) {
        return List<int>.unmodifiable(bytes.sublist(12));
      }
      return null;
    } on FormatException { return null; }
  }
  static List<int>? _decode64(String value, int length) { try { final bytes = base64.decode(value); return bytes.length == length ? bytes : null; } on FormatException { return null; } }
  static List<int>? _decodeHex(String value) { if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(value)) return null; return List<int>.generate(32, (i) => int.parse(value.substring(i * 2, i * 2 + 2), radix: 16)); }
}
