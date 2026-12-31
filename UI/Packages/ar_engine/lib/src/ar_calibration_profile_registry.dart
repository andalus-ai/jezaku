import 'ar_calibration_capture_validation.dart';
import 'ar_sensor_observation.dart';
import 'ar_verified_camera_intrinsics.dart';
import 'ar_verified_sensor_camera_extrinsics.dart';
import 'models/ar_spatial_transform.dart';

/// Lifecycle of a registered calibration bundle.
enum ARCalibrationRegistryState { draft, active, revoked, superseded }

/// Stable, exact identity required to resolve a camera calibration bundle.
class ARCalibrationDeviceIdentity {
  const ARCalibrationDeviceIdentity({
    required this.platformId,
    required this.deviceModelId,
    required this.cameraId,
    required this.lensId,
    required this.sensorFrameId,
    required this.cameraFrameId,
  });

  final String platformId;
  final String deviceModelId;
  final String cameraId;
  final String lensId;
  final String sensorFrameId;
  final String cameraFrameId;

  bool get isValid => [
    platformId, deviceModelId, cameraId, lensId, sensorFrameId, cameraFrameId,
  ].every((value) => value.trim().isNotEmpty);

  bool matches(ARCalibrationDeviceIdentity other) =>
      platformId == other.platformId &&
      deviceModelId == other.deviceModelId &&
      cameraId == other.cameraId &&
      lensId == other.lensId &&
      sensorFrameId == other.sensorFrameId &&
      cameraFrameId == other.cameraFrameId;
}

/// A versioned registry entry. Evidence and review are bound to one digest.
class ARCalibrationProfileRecord {
  ARCalibrationProfileRecord({
    required this.profileId,
    required this.version,
    required this.evidenceDigest,
    required this.intrinsics,
    required this.extrinsics,
    required this.validationReport,
    required this.review,
    this.state = ARCalibrationRegistryState.draft,
    this.registeredAt,
    this.registeredBy,
    this.activatedAt,
    this.activatedBy,
    this.revokedAt,
    this.revokedBy,
    this.lifecycleReason,
  }) {
    if (profileId.trim().isEmpty || version <= 0 ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(evidenceDigest) ||
        (registeredBy != null && registeredBy!.trim().isEmpty) ||
        (activatedBy != null && activatedBy!.trim().isEmpty) ||
        (revokedBy != null && revokedBy!.trim().isEmpty) ||
        (lifecycleReason != null && lifecycleReason!.trim().isEmpty)) {
      throw ArgumentError('Calibration registry profile metadata is invalid.');
    }
    if (intrinsics.platformId != extrinsics.platformId ||
        intrinsics.deviceModelId != extrinsics.deviceModelId ||
        intrinsics.cameraId != extrinsics.cameraId ||
        intrinsics.cameraFrameId != extrinsics.cameraFrameId ||
        intrinsics.lensId != extrinsics.lensId ||
        intrinsics.calibratedAt != extrinsics.calibratedAt ||
        intrinsics.validUntil != extrinsics.validUntil) {
      throw ArgumentError('Intrinsics and extrinsics must describe the same exact camera calibration lifecycle.');
    }
    if (review.profileEvidenceDigest.toLowerCase() != evidenceDigest.toLowerCase() ||
        validationReport.profileEvidenceDigest.toLowerCase() != evidenceDigest.toLowerCase() ||
        !review.canPublish(validationReport)) {
      throw ArgumentError('Profile evidence must have accepted validation and matching human approval.');
    }
    if (state == ARCalibrationRegistryState.active &&
        (activatedAt == null || activatedBy == null)) {
      throw ArgumentError('An active profile requires activation provenance.');
    }
    if (state == ARCalibrationRegistryState.revoked &&
        (revokedAt == null || revokedBy == null)) {
      throw ArgumentError('A revoked profile requires revocation provenance.');
    }
  }

  final String profileId;
  final int version;
  final String evidenceDigest;
  final ARVerifiedCameraIntrinsics intrinsics;
  final ARVerifiedSensorCameraExtrinsics extrinsics;
  final ARCalibrationValidationReport validationReport;
  final ARCalibrationProfileReview review;
  final ARCalibrationRegistryState state;
  final DateTime? registeredAt;
  final String? registeredBy;
  final DateTime? activatedAt;
  final String? activatedBy;
  final DateTime? revokedAt;
  final String? revokedBy;
  final String? lifecycleReason;

  ARCalibrationDeviceIdentity get identity => ARCalibrationDeviceIdentity(
    platformId: intrinsics.platformId,
    deviceModelId: intrinsics.deviceModelId,
    cameraId: intrinsics.cameraId,
    lensId: intrinsics.lensId,
    sensorFrameId: extrinsics.sensorFrameId,
    cameraFrameId: intrinsics.cameraFrameId,
  );

  bool isCompatibleAt(DateTime now) =>
      identity.isValid &&
      intrinsics.validUntil == extrinsics.validUntil &&
      !now.isBefore(intrinsics.calibratedAt) &&
      now.isBefore(intrinsics.validUntil);
}

/// Request to resolve both camera calibration components atomically.
class ARCalibrationResolutionRequest {
  const ARCalibrationResolutionRequest({
    required this.identity,
    required this.imageGeometry,
    required this.sensorObservation,
    required this.now,
    required this.maxCalibrationAge,
    required this.maxRmsReprojectionErrorPixels,
    required this.maxMaxReprojectionErrorPixels,
  });

  final ARCalibrationDeviceIdentity identity;
  final ARCameraImageGeometry imageGeometry;
  final ARSensorObservation sensorObservation;
  final DateTime now;
  final Duration maxCalibrationAge;
  final double maxRmsReprojectionErrorPixels;
  final double maxMaxReprojectionErrorPixels;
}

enum ARCalibrationResolutionFailure {
  none,
  invalidRequest,
  noExactActiveProfile,
  ambiguousActiveProfiles,
  profileExpired,
  profileIdentityMismatch,
  imageGeometryMismatch,
  sensorFrameMismatch,
  calibrationTooOld,
  calibrationQualityRejected,
}

/// A pair of intrinsics and extrinsics resolved from one registry version.
class ARResolvedCalibrationProfile {
  const ARResolvedCalibrationProfile({
    required this.profileId,
    required this.version,
    required this.evidenceDigest,
    required this.intrinsics,
    required this.extrinsics,
    required this.resolvedAt,
  });

  final String profileId;
  final int version;
  final String evidenceDigest;
  final ARCameraIntrinsics intrinsics;
  final ARSpatialTransform extrinsics;
  final DateTime resolvedAt;
}

class ARCalibrationResolutionResult {
  const ARCalibrationResolutionResult._(this.profile, this.failure);
  const ARCalibrationResolutionResult.success(ARResolvedCalibrationProfile value)
      : this._(value, ARCalibrationResolutionFailure.none);
  const ARCalibrationResolutionResult.failure(ARCalibrationResolutionFailure value)
      : this._(null, value);

  final ARResolvedCalibrationProfile? profile;
  final ARCalibrationResolutionFailure failure;
  bool get isResolved => profile != null && failure == ARCalibrationResolutionFailure.none;
}

/// In-memory reference registry with explicit lifecycle transitions.
///
/// Persistence, actor authentication, authorization, distributed consistency,
/// and tamper-evident audit storage belong to the host/backend implementation.
class ARCalibrationProfileRegistry {
  final List<ARCalibrationProfileRecord> _profiles = [];
  final List<ARCalibrationRegistryEvent> _events = [];

  List<ARCalibrationProfileRecord> get profiles => List.unmodifiable(_profiles);
  List<ARCalibrationRegistryEvent> get events => List.unmodifiable(_events);

  void register(ARCalibrationProfileRecord profile, {
    required DateTime at,
    required String actorId,
  }) {
    if (actorId.trim().isEmpty || profile.state != ARCalibrationRegistryState.draft ||
        profile.registeredAt != null || profile.registeredBy != null ||
        _profiles.any((entry) => entry.profileId == profile.profileId &&
            entry.version == profile.version)) {
      throw ArgumentError('Only a new draft profile with unique ID/version can be registered.');
    }
    _profiles.add(ARCalibrationProfileRecord(
      profileId: profile.profileId, version: profile.version,
      evidenceDigest: profile.evidenceDigest, intrinsics: profile.intrinsics,
      extrinsics: profile.extrinsics, validationReport: profile.validationReport,
      review: profile.review, state: ARCalibrationRegistryState.draft,
      registeredAt: at, registeredBy: actorId,
    ));
    _events.add(ARCalibrationRegistryEvent(
      profileId: profile.profileId, version: profile.version,
      action: ARCalibrationRegistryAction.registered, at: at, actorId: actorId,
    ));
  }

  void activate({
    required String profileId,
    required int version,
    required DateTime at,
    required String actorId,
  }) {
    final index = _indexOf(profileId, version);
    final current = _profiles[index];
    if (actorId.trim().isEmpty || current.state != ARCalibrationRegistryState.draft ||
        !current.isCompatibleAt(at) || !current.review.canPublish(current.validationReport)) {
      throw StateError('Profile cannot be activated: approval, compatibility or lifecycle gate failed.');
    }
    _profiles[index] = ARCalibrationProfileRecord(
      profileId: current.profileId, version: current.version,
      evidenceDigest: current.evidenceDigest, intrinsics: current.intrinsics,
      extrinsics: current.extrinsics, validationReport: current.validationReport,
      review: current.review, state: ARCalibrationRegistryState.active,
      registeredAt: current.registeredAt, registeredBy: current.registeredBy,
      activatedAt: at, activatedBy: actorId,
    );
    _events.add(ARCalibrationRegistryEvent(
      profileId: profileId, version: version,
      action: ARCalibrationRegistryAction.activated, at: at, actorId: actorId,
    ));
  }

  void revoke({
    required String profileId,
    required int version,
    required DateTime at,
    required String actorId,
    required String reason,
  }) {
    final index = _indexOf(profileId, version);
    final current = _profiles[index];
    if (actorId.trim().isEmpty || reason.trim().isEmpty ||
        current.state != ARCalibrationRegistryState.active ||
        at.isBefore(current.activatedAt!)) {
      throw StateError('Only an active profile can be revoked with valid provenance.');
    }
    _profiles[index] = ARCalibrationProfileRecord(
      profileId: current.profileId, version: current.version,
      evidenceDigest: current.evidenceDigest, intrinsics: current.intrinsics,
      extrinsics: current.extrinsics, validationReport: current.validationReport,
      review: current.review, state: ARCalibrationRegistryState.revoked,
      registeredAt: current.registeredAt, registeredBy: current.registeredBy,
      activatedAt: current.activatedAt, activatedBy: current.activatedBy,
      revokedAt: at, revokedBy: actorId, lifecycleReason: reason,
    );
    _events.add(ARCalibrationRegistryEvent(
      profileId: profileId, version: version,
      action: ARCalibrationRegistryAction.revoked, at: at,
      actorId: actorId, reason: reason,
    ));
  }

  /// Low-level exact-identity selection only; this does not verify signatures,\n  /// root lifecycle or revocation. Precision-sensitive code must use\n  /// ARCalibrationRuntimeAccess instead.\n  @Deprecated('Use ARCalibrationRuntimeAccess for precision-sensitive resolution.')\n  ARCalibrationResolutionResult resolve(ARCalibrationResolutionRequest request) {
    if (!request.identity.isValid || request.maxCalibrationAge.isNegative ||
        !request.maxRmsReprojectionErrorPixels.isFinite ||
        !request.maxMaxReprojectionErrorPixels.isFinite ||
        request.maxRmsReprojectionErrorPixels < 0 ||
        request.maxMaxReprojectionErrorPixels < 0 ||
        !request.sensorObservation.hasFiniteValues) {
      return const ARCalibrationResolutionResult.failure(
        ARCalibrationResolutionFailure.invalidRequest);
    }
    final candidates = _profiles.where((profile) =>
      profile.state == ARCalibrationRegistryState.active &&
      profile.identity.matches(request.identity)).toList();
    if (candidates.isEmpty) {
      return const ARCalibrationResolutionResult.failure(
        ARCalibrationResolutionFailure.noExactActiveProfile);
    }
    if (candidates.length != 1) {
      return const ARCalibrationResolutionResult.failure(
        ARCalibrationResolutionFailure.ambiguousActiveProfiles);
    }
    final profile = candidates.single;
    if (profile.extrinsics.sensorFrameId != request.sensorObservation.coordinateFrameId) {
      return const ARCalibrationResolutionResult.failure(
        ARCalibrationResolutionFailure.sensorFrameMismatch);
    }
    if (!profile.isCompatibleAt(request.now)) {
      return const ARCalibrationResolutionResult.failure(
        ARCalibrationResolutionFailure.profileExpired);
    }
    if (!profile.intrinsics.imageGeometry.matches(request.imageGeometry)) {
      return const ARCalibrationResolutionResult.failure(
        ARCalibrationResolutionFailure.imageGeometryMismatch);
    }
    final age = request.now.difference(profile.intrinsics.calibratedAt);
    if (age > request.maxCalibrationAge) {
      return const ARCalibrationResolutionResult.failure(
        ARCalibrationResolutionFailure.calibrationTooOld);
    }
    final intrinsics = profile.intrinsics.resolve(
      platformId: request.identity.platformId,
      deviceModelId: request.identity.deviceModelId,
      cameraId: request.identity.cameraId,
      cameraFrameId: request.identity.cameraFrameId,
      lensId: request.identity.lensId,
      imageGeometry: request.imageGeometry,
      now: request.now,
      maxCalibrationAge: request.maxCalibrationAge,
      maxRmsReprojectionErrorPixels: request.maxRmsReprojectionErrorPixels,
      maxMaxReprojectionErrorPixels: request.maxMaxReprojectionErrorPixels,
    );
    final extrinsics = profile.extrinsics.resolve(
      platformId: request.identity.platformId,
      deviceModelId: request.identity.deviceModelId,
      cameraId: request.identity.cameraId,
      lensId: request.identity.lensId,
      observation: request.sensorObservation,
      now: request.now,
      maxCalibrationAge: request.maxCalibrationAge,
    );
    if (intrinsics == null || extrinsics == null) {
      return const ARCalibrationResolutionResult.failure(
        ARCalibrationResolutionFailure.calibrationQualityRejected);
    }
    return ARCalibrationResolutionResult.success(ARResolvedCalibrationProfile(
      profileId: profile.profileId, version: profile.version,
      evidenceDigest: profile.evidenceDigest, intrinsics: intrinsics,
      extrinsics: extrinsics, resolvedAt: request.now,
    ));
  }

  int _indexOf(String profileId, int version) {
    final index = _profiles.indexWhere((entry) =>
      entry.profileId == profileId && entry.version == version);
    if (index < 0) throw StateError('Calibration profile version was not found.');
    return index;
  }
}

enum ARCalibrationRegistryAction { registered, activated, revoked }

class ARCalibrationRegistryEvent {
  const ARCalibrationRegistryEvent({
    required this.profileId, required this.version, required this.action,
    required this.at, required this.actorId, this.reason,
  });
  final String profileId;
  final int version;
  final ARCalibrationRegistryAction action;
  final DateTime at;
  final String actorId;
  final String? reason;
}
