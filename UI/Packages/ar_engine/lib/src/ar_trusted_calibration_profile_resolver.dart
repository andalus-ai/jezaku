import 'dart:convert';

import 'ar_calibration_profile_registry.dart';
import 'ar_calibration_trust_runtime.dart';
import 'ar_calibration_trust_roots.dart';

abstract interface class ARCalibrationPackageSignatureVerifier {
  Future<bool> verifyEd25519({
    required List<int> publicKey,
    required List<int> message,
    required List<int> signature,
  });
}

class ARCalibrationProfileTrustProof {
  const ARCalibrationProfileTrustProof({
    required this.publisherKeyId,
    required this.publisherSignedAt,
    required this.publisherSignatureBase64,
    required this.reviewerKeyId,
    required this.reviewerSignatureBase64,
    required this.reviewerAttestationPayload,
  });
  final String publisherKeyId;
  final DateTime publisherSignedAt;
  final String publisherSignatureBase64;
  final String reviewerKeyId;
  final String reviewerSignatureBase64;
  final String reviewerAttestationPayload;
}

enum ARCalibrationProfileTrustFailure {
  none,
  profileNotResolved,
  profileExpired,
  proofMissing,
  malformedProof,
  trustRuntimeNotRestored,
  trustRootMismatch,
  publisherKeyUntrusted,
  reviewerKeyUntrusted,
  publisherSignatureInvalid,
  reviewerSignatureInvalid,
  revocationRejected,
  trustStateChanged,
}

final class ARTrustedCalibrationResolution {
  const ARTrustedCalibrationResolution._({
    required this.profile,
    required this.failure,
    this.trustRevision,
    this.publisherKeyId,
    this.publisherSignedAt,
    this.reviewerKeyId,
    this.reviewerSignedAt,
    this.request,
  });

  const ARTrustedCalibrationResolution._success(
    ARResolvedCalibrationProfile value, {
    required int trustRevision,
    required String publisherKeyId,
    required DateTime publisherSignedAt,
    required String reviewerKeyId,
    required DateTime reviewerSignedAt,
    required ARCalibrationResolutionRequest request,
  }) : this._(
          profile: value,
          failure: ARCalibrationProfileTrustFailure.none,
          trustRevision: trustRevision,
          publisherKeyId: publisherKeyId,
          publisherSignedAt: publisherSignedAt,
          reviewerKeyId: reviewerKeyId,
          reviewerSignedAt: reviewerSignedAt,
          request: request,
        );

  const ARTrustedCalibrationResolution.failure(
    ARCalibrationProfileTrustFailure value,
  ) : this._(profile: null, failure: value);

  final ARResolvedCalibrationProfile? profile;
  final ARCalibrationProfileTrustFailure failure;
  final int? trustRevision;
  final String? publisherKeyId;
  final DateTime? publisherSignedAt;
  final String? reviewerKeyId;
  final DateTime? reviewerSignedAt;
  final ARCalibrationResolutionRequest? request;

  bool get isTrusted =>
      profile != null && failure == ARCalibrationProfileTrustFailure.none;
}

/// Fail-closed decorator. Proofs must be associated with one immutable profile
/// version. Precision-sensitive consumers should use ARCalibrationRuntimeAccess.
final class ARTrustedCalibrationProfileResolver {
  ARTrustedCalibrationProfileResolver({
    required this.registry,
    required this.trustRuntime,
    required this.signatureVerifier,
    required this.proofFor,
    required this.now,
    this.maximumManifestAge = const Duration(days: 30),
    this.maximumRevocationOfflineAge = const Duration(hours: 24),
  });

  final ARCalibrationProfileRegistry registry;
  final ARCalibrationTrustRuntime trustRuntime;
  final ARCalibrationPackageSignatureVerifier signatureVerifier;
  final ARCalibrationProfileTrustProof? Function(String profileId, int version)
      proofFor;
  final DateTime Function() now;
  final Duration maximumManifestAge;
  final Duration maximumRevocationOfflineAge;

  Future<ARTrustedCalibrationResolution> resolve(
    ARCalibrationResolutionRequest request,
  ) async {
    if (!trustRuntime.isRestored) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.trustRuntimeNotRestored,
      );
    }
    final trustSnapshot = trustRuntime.snapshot;
    if (!trustSnapshot.isStructurallyValid ||
        trustSnapshot.trustRoots.pinnedRootKeyId !=
            trustSnapshot.rootAnchors.activeRoot.keyId) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.trustRootMismatch,
      );
    }

    final instant = now();
    if (!request.now.isUtc || !instant.isUtc ||
        request.now.isAfter(instant.add(const Duration(seconds: 5))) ||
        request.now.isBefore(instant.subtract(const Duration(seconds: 5)))) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.malformedProof,
      );
    }
    // The trusted decorator adds the proof/runtime checks omitted by the raw selector.
    // ignore: deprecated_member_use
    final resolved = registry.resolve(request);
    final profile = resolved.profile;
    if (profile == null) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.profileNotResolved,
      );
    }
    if (!profile.isCompatibleAt(instant) ||
        instant.difference(profile.intrinsics.calibratedAt) > request.maxCalibrationAge) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.profileExpired,
      );
    }
    final proof = proofFor(profile.profileId, profile.version);
    if (proof == null) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.proofMissing,
      );
    }

    final publisherKey = trustSnapshot.trustRoots.keys[proof.publisherKeyId];
    final reviewerKey = trustSnapshot.trustRoots.keys[proof.reviewerKeyId];
    final publisherSignature = _decode64(proof.publisherSignatureBase64, 64);
    final reviewerSignature = _decode64(proof.reviewerSignatureBase64, 64);
    final digest = _decodeHex(profile.evidenceDigest);
    final reviewedAt = profile.review.reviewedAt;
    if (publisherKey == null ||
        reviewerKey == null ||
        proof.publisherKeyId == proof.reviewerKeyId ||
        publisherKey.publicKeyBase64 == reviewerKey.publicKeyBase64 ||
        publisherSignature == null ||
        reviewerSignature == null ||
        digest == null ||
        proof.reviewerAttestationPayload.isEmpty ||
        !proof.publisherSignedAt.isUtc ||
        reviewedAt == null ||
        !reviewedAt.isUtc) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.malformedProof,
      );
    }

    if (!_matchesReviewerAttestation(profile, proof.reviewerAttestationPayload)) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.malformedProof,
      );
    }

    final roots = trustSnapshot.trustRoots;
    if (roots.evaluate(
          keyId: proof.publisherKeyId,
          purpose: ARCalibrationSigningKeyPurpose.publisher,
          signedAt: proof.publisherSignedAt,
          now: instant,
          maximumManifestAge: maximumManifestAge,
        ) !=
        ARCalibrationSigningKeyDecision.trusted) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.publisherKeyUntrusted,
      );
    }
    if (roots.evaluate(
          keyId: proof.reviewerKeyId,
          purpose: ARCalibrationSigningKeyPurpose.reviewer,
          signedAt: reviewedAt,
          now: instant,
          maximumManifestAge: maximumManifestAge,
        ) !=
        ARCalibrationSigningKeyDecision.trusted) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.reviewerKeyUntrusted,
      );
    }

    final publisherBytes = _decodeEd25519PublicKey(publisherKey.publicKeyBase64);
    final reviewerBytes = _decodeEd25519PublicKey(reviewerKey.publicKeyBase64);
    if (publisherBytes == null || reviewerBytes == null) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.malformedProof,
      );
    }
    if (!await signatureVerifier.verifyEd25519(
      publicKey: publisherBytes,
      message: digest,
      signature: publisherSignature,
    )) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.publisherSignatureInvalid,
      );
    }
    if (!await signatureVerifier.verifyEd25519(
      publicKey: reviewerBytes,
      message: utf8.encode(proof.reviewerAttestationPayload),
      signature: reviewerSignature,
    )) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.reviewerSignatureInvalid,
      );
    }

    if (trustRuntime.snapshot.revision != trustSnapshot.revision ||
        trustRuntime.snapshot.rootAnchors.activeRoot.keyId !=
            trustSnapshot.rootAnchors.activeRoot.keyId) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.trustStateChanged,
      );
    }
    if (trustRuntime.evaluateProfile(
          profileId: profile.profileId,
          version: profile.version,
          evidenceDigest: profile.evidenceDigest,
          now: instant,
          maximumOfflineAge: maximumRevocationOfflineAge,
        ) !=
        ARCalibrationTrustDecision.trusted) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.revocationRejected,
      );
    }
    if (trustRuntime.snapshot.revision != trustSnapshot.revision) {
      return const ARTrustedCalibrationResolution.failure(
        ARCalibrationProfileTrustFailure.trustStateChanged,
      );
    }

    return ARTrustedCalibrationResolution._success(
      profile,
      trustRevision: trustSnapshot.revision,
      publisherKeyId: proof.publisherKeyId,
      publisherSignedAt: proof.publisherSignedAt,
      reviewerKeyId: proof.reviewerKeyId,
      reviewerSignedAt: reviewedAt,
      request: request,
    );
  }

  static bool _matchesReviewerAttestation(
    ARCalibrationProfileRecord profile,
    String payload,
  ) {
    final parts = payload.split('|');
    final review = profile.review;
    final reviewedAt = review.reviewedAt;
    final reviewerId = review.reviewerId;
    if (parts.length != 17 ||
        reviewedAt == null ||
        reviewerId == null ||
        review.decision != ARCalibrationReviewDecision.approved) {
      return false;
    }
    final identity = profile.identity;
    final expected = [
      'JEZAKU-CALIBRATION-REVIEW-V1',
      profile.profileId,
      profile.version.toString(),
      identity.platformId,
      identity.deviceModelId,
      identity.cameraId,
      identity.lensId,
      identity.sensorFrameId,
      identity.cameraFrameId,
      profile.intrinsics.imageGeometry.fingerprint,
      null,
      null,
      profile.evidenceDigest.toLowerCase(),
      review.validationSessionId,
      reviewerId,
      null,
      'APPROVED',
    ];
    for (var i = 0; i < expected.length; i++) {
      final value = expected[i];
      if (value != null && parts[i] != value) return false;
    }
    return _matchesJavaInstant(parts[10], profile.intrinsics.calibratedAt) &&
        _matchesJavaInstant(parts[11], profile.intrinsics.validUntil) &&
        _matchesJavaInstant(parts[15], reviewedAt);
  }

  /// Returns false when Java's nanosecond timestamp contains precision that
  /// Dart DateTime cannot preserve exactly (for example, non-zero digits 7–9).
  static bool isJavaInstantExactlyRepresentable(String value) {
    try {
      final parsed = DateTime.parse(value);
      return parsed.isUtc && _javaInstant(parsed) == value;
    } on FormatException {
      return false;
    }
  }

  static bool _matchesJavaInstant(String value, DateTime expected) {
    if (!isJavaInstantExactlyRepresentable(value)) return false;
    return DateTime.parse(value).toUtc() == expected.toUtc();
  }

  /// Matches Java Instant.toString() fractional precision for UTC timestamps.
  static String _javaInstant(DateTime value) {
    final iso = value.toUtc().toIso8601String();
    final z = iso.endsWith('Z') ? iso.length - 1 : iso.length;
    final dot = iso.indexOf('.', iso.indexOf('T'));
    if (dot < 0 || dot > z) return iso;
    var fraction = iso.substring(dot, z);
    while (fraction.endsWith('0')) {
      fraction = fraction.substring(0, fraction.length - 1);
    }
    return fraction == '.'
        ? '${iso.substring(0, dot)}Z'
        : '${iso.substring(0, dot)}${fraction}Z';
  }

  static List<int>? _decodeEd25519PublicKey(String value) {
    const spkiPrefix = [
      0x30, 0x2a, 0x30, 0x05, 0x06,
      0x03, 0x2b, 0x65, 0x70, 0x03,
      0x21, 0x00,
    ];
    try {
      final bytes = base64.decode(value);
      if (bytes.length == 32) return List<int>.unmodifiable(bytes);
      if (bytes.length == 44 &&
          List.generate(12, (i) => bytes[i] == spkiPrefix[i]).every((v) => v)) {
        return List<int>.unmodifiable(bytes.sublist(12));
      }
      return null;
    } on FormatException {
      return null;
    }
  }

  static List<int>? _decode64(String value, int length) {
    try {
      final bytes = base64.decode(value);
      return bytes.length == length ? bytes : null;
    } on FormatException {
      return null;
    }
  }

  static List<int>? _decodeHex(String value) {
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(value)) return null;
    return List<int>.generate(
      32,
      (i) => int.parse(value.substring(i * 2, i * 2 + 2), radix: 16),
    );
  }
}
