import 'ar_calibration_profile_registry.dart';
import 'ar_calibration_trust_runtime.dart';
import 'ar_calibration_trust_roots.dart';
import 'ar_trusted_calibration_profile_resolver.dart';

/// A short-lived calibration capability bound to one trust-runtime revision.
/// Consumers must call [isCurrentAt] immediately before applying it.
class ARTrustedCalibrationLease {
  const ARTrustedCalibrationLease._({
    required this.profile,
    required this.trustRevision,
    required this.publisherKeyId,
    required this.publisherSignedAt,
    required this.reviewerKeyId,
    required this.reviewerSignedAt,
    required this.maximumCalibrationAge,
  });

  final ARResolvedCalibrationProfile profile;
  final int trustRevision;
  final String publisherKeyId;
  final DateTime publisherSignedAt;
  final String reviewerKeyId;
  final DateTime reviewerSignedAt;
  final Duration maximumCalibrationAge;

  bool isCurrentAt({
    required ARCalibrationTrustRuntime runtime,
    required DateTime now,
    required Duration maximumManifestAge,
    required Duration maximumRevocationOfflineAge,
  }) {
    if (!runtime.isRestored ||
        !now.isUtc ||
        runtime.snapshot.revision != trustRevision ||
        runtime.snapshot.trustRoots.pinnedRootKeyId !=
            runtime.snapshot.rootAnchors.activeRoot.keyId ||
        now.isBefore(profile.intrinsics.calibratedAt) ||
        !now.isBefore(profile.intrinsics.validUntil) ||
        now.difference(profile.intrinsics.calibratedAt) > maximumCalibrationAge) {
      return false;
    }
    final roots = runtime.snapshot.trustRoots;
    if (roots.evaluate(
          keyId: publisherKeyId,
          purpose: ARCalibrationSigningKeyPurpose.publisher,
          signedAt: publisherSignedAt,
          now: now,
          maximumManifestAge: maximumManifestAge,
        ) !=
        ARCalibrationSigningKeyDecision.trusted) {
      return false;
    }
    if (roots.evaluate(
          keyId: reviewerKeyId,
          purpose: ARCalibrationSigningKeyPurpose.reviewer,
          signedAt: reviewerSignedAt,
          now: now,
          maximumManifestAge: maximumManifestAge,
        ) !=
        ARCalibrationSigningKeyDecision.trusted) {
      return false;
    }
    return runtime.evaluateProfile(
          profileId: profile.profileId,
          version: profile.version,
          evidenceDigest: profile.evidenceDigest,
          now: now,
          maximumOfflineAge: maximumRevocationOfflineAge,
        ) ==
        ARCalibrationTrustDecision.trusted;
  }
}

/// The supported precision-sensitive access gateway. It returns a lease only
/// after the proof resolver succeeds and the trust revision is still current.
class ARCalibrationRuntimeAccess {
  const ARCalibrationRuntimeAccess({
    required this.source,
    required this.trustRuntime,
    this.maximumManifestAge = const Duration(days: 30),
    this.maximumRevocationOfflineAge = const Duration(hours: 24),
  });

  final ARTrustedCalibrationProfileResolver source;
  final ARCalibrationTrustRuntime trustRuntime;
  final Duration maximumManifestAge;
  final Duration maximumRevocationOfflineAge;

  Future<ARTrustedCalibrationLease?> resolve(
    ARCalibrationResolutionRequest request,
  ) async {
    if (!identical(source.trustRuntime, trustRuntime) ||
        !trustRuntime.isRestored) {
      return null;
    }
    final result = await source.resolve(request);
    final profile = result.profile;
    final revision = result.trustRevision;
    final publisherKeyId = result.publisherKeyId;
    final publisherSignedAt = result.publisherSignedAt;
    final reviewerKeyId = result.reviewerKeyId;
    final reviewerSignedAt = result.reviewerSignedAt;
    if (!result.isTrusted ||
        !identical(result.request, request) ||
        profile == null ||
        revision == null ||
        publisherKeyId == null ||
        publisherSignedAt == null ||
        reviewerKeyId == null ||
        reviewerSignedAt == null ||
        revision != trustRuntime.snapshot.revision) {
      return null;
    }
    final lease = ARTrustedCalibrationLease._(
      profile: profile,
      trustRevision: revision,
      publisherKeyId: publisherKeyId,
      publisherSignedAt: publisherSignedAt,
      reviewerKeyId: reviewerKeyId,
      reviewerSignedAt: reviewerSignedAt,
      maximumCalibrationAge: request.maxCalibrationAge,
    );
    return lease.isCurrentAt(
      runtime: trustRuntime,
      now: request.now,
      maximumManifestAge: maximumManifestAge,
      maximumRevocationOfflineAge: maximumRevocationOfflineAge,
    ) ? lease : null;
  }

  /// Re-runs profile selection, signature verification and trust policy.
  /// A cached lease is never refreshed by revision checks alone.
  Future<ARTrustedCalibrationLease?> revalidate(
    ARTrustedCalibrationLease previous,
    ARCalibrationResolutionRequest request,
  ) async {
    final current = await resolve(request);
    if (current == null ||
        current.profile.profileId != previous.profile.profileId ||
        current.profile.version != previous.profile.version ||
        current.profile.evidenceDigest != previous.profile.evidenceDigest) {
      return null;
    }
    return current;
  }
}

/// Safe cache facade. It retains request providers, not usable calibration
/// objects. Every read resolves and verifies again against the current trust
/// runtime, so no stale resolved calibration is returned through this API.
class ARTrustedCalibrationProfileCache {
  ARTrustedCalibrationProfileCache(this.access);

  final ARCalibrationRuntimeAccess access;
  final Map<String, ARCalibrationResolutionRequest Function()> _requestProviders =
      {};

  void remember(
    String cacheKey,
    ARCalibrationResolutionRequest Function() requestProvider,
  ) {
    if (cacheKey.trim().isEmpty) {
      throw ArgumentError.value(cacheKey, 'cacheKey');
    }
    _requestProviders[cacheKey] = requestProvider;
  }

  Future<ARTrustedCalibrationLease?> read(String cacheKey) async {
    final requestProvider = _requestProviders[cacheKey];
    if (requestProvider == null) return null;
    return access.resolve(requestProvider());
  }

  void invalidate(String cacheKey) => _requestProviders.remove(cacheKey);
  void clear() => _requestProviders.clear();
  int get length => _requestProviders.length;
}
