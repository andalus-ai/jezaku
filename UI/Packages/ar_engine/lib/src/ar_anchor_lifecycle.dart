import 'ar_spatial_confidence.dart';
import 'ar_tracking_state_v2.dart';
import 'models/ar_pose.dart';

/// Persistence guarantee declared by the provider for an anchor.
///
/// These values describe provider guarantees, not a promise that the anchor
/// will remain available forever. Consumers must still check lifecycle,
/// expiry, provider identity and current tracking.
enum ARAnchorPersistenceScope {
  sessionOnly,
  deviceLocal,
  sharedCloud,
  geospatial,
}

/// Lifecycle state for a provider-backed anchor reference.
enum ARAnchorLifecycleStatus {
  candidate,
  tracking,
  limited,
  lost,
  expired,
  removed,
  invalid,
}

/// Why an anchor cannot currently be used for precision-sensitive interaction.
enum ARAnchorUsabilityReason {
  usable,
  notTracking,
  trackingNotFresh,
  anchorObservationStale,
  anchorNotActive,
  confidenceUnavailable,
  confidenceNotGood,
  confidenceStale,
  uncertaintyUnknown,
  uncertaintyExceeded,
  expired,
  sessionMismatch,
  providerMismatch,
  providerIdentityMissing,
}

/// Stable Jezaku identity plus provider-scoped identity and lifecycle evidence.
///
/// This value object deliberately does not claim that [providerAnchorId] is
/// portable between providers or sessions. [id] is the application identity;
/// provider identifiers remain scoped by [provider] and [sessionId].
class ARAnchorLifecycle {
  ARAnchorLifecycle({
    required this.id,
    required this.provider,
    required this.providerAnchorId,
    required this.sessionId,
    required this.frameId,
    required this.persistence,
    required this.status,
    required DateTime createdAt,
    required DateTime observedAt,
    DateTime? expiresAt,
    this.pose,
    this.confidence,
  })  : createdAt = createdAt.toUtc(),
        observedAt = observedAt.toUtc(),
        expiresAt = expiresAt?.toUtc() {
    _requireText(id, 'id');
    _requireText(provider, 'provider');
    _requireText(providerAnchorId, 'providerAnchorId');
    _requireText(sessionId, 'sessionId');
    _requireText(frameId, 'frameId');
    final expiry = this.expiresAt;
    if (expiry != null && !expiry.isAfter(this.createdAt)) {
      throw ArgumentError.value(
        expiresAt,
        'expiresAt',
        'Must be later than createdAt.',
      );
    }
  }

  /// Stable application-level anchor identifier.
  final String id;

  /// Provider namespace, e.g. arcore or arkit.
  final String provider;

  /// Identifier meaningful only within its provider/session scope.
  final String providerAnchorId;

  /// Session that created/observed this anchor.
  final String sessionId;

  /// Coordinate frame in which [pose] is expressed.
  final String frameId;

  final ARAnchorPersistenceScope persistence;
  final ARAnchorLifecycleStatus status;
  final DateTime createdAt;
  final DateTime observedAt;
  final DateTime? expiresAt;
  final ARPose? pose;
  final ARSpatialConfidence? confidence;

  bool isExpiredAt(DateTime now) =>
      expiresAt != null && !now.toUtc().isBefore(expiresAt!);

  /// Assess whether this anchor is safe for a precision-sensitive interaction.
  ///
  /// All uncertainty thresholds are use-case policy. Missing confidence or
  /// missing uncertainty fails closed. This does not authorize publication,
  /// visibility, or backend access.
  ARAnchorUsability assessUsability({
    required DateTime now,
    required Duration maxTrackingFrameAge,
    Duration maxAnchorAge = const Duration(seconds: 30),
    required Duration maxConfidenceAge,
    required double maxHorizontalUncertaintyMeters,
    required double maxVerticalUncertaintyMeters,
    required double maxHeadingUncertaintyDegrees,
    required ARTrackingSnapshot tracking,
    String? expectedProvider,
    String? expectedSessionId,
  }) {
    final instant = now.toUtc();
    if (isExpiredAt(instant)) {
      return const ARAnchorUsability(ARAnchorUsabilityReason.expired);
    }
    if (expectedProvider != null && expectedProvider != provider) {
      return const ARAnchorUsability(ARAnchorUsabilityReason.providerMismatch);
    }
    if (persistence == ARAnchorPersistenceScope.sessionOnly &&
        expectedSessionId != null &&
        expectedSessionId != sessionId) {
      return const ARAnchorUsability(ARAnchorUsabilityReason.sessionMismatch);
    }
    if (tracking.provider != null && tracking.provider != provider) {
      return const ARAnchorUsability(ARAnchorUsabilityReason.providerMismatch);
    }
    final anchorAge = instant.difference(observedAt);
    if (anchorAge.isNegative || anchorAge > maxAnchorAge) {
      return const ARAnchorUsability(
        ARAnchorUsabilityReason.anchorObservationStale,
      );
    }
    if (status != ARAnchorLifecycleStatus.tracking) {
      return const ARAnchorUsability(ARAnchorUsabilityReason.anchorNotActive);
    }
    if (!tracking.isTracking) {
      return const ARAnchorUsability(ARAnchorUsabilityReason.notTracking);
    }
    if (!tracking.hasFreshFrame(instant, maxTrackingFrameAge)) {
      return const ARAnchorUsability(ARAnchorUsabilityReason.trackingNotFresh);
    }
    final evidence = confidence;
    if (evidence == null || evidence.quality == ARSpatialQuality.unavailable) {
      return const ARAnchorUsability(
        ARAnchorUsabilityReason.confidenceUnavailable,
      );
    }
    if (evidence.quality != ARSpatialQuality.good || !evidence.isTracking) {
      return const ARAnchorUsability(ARAnchorUsabilityReason.confidenceNotGood);
    }
    if (!evidence.isFreshAt(instant, maxConfidenceAge)) {
      return const ARAnchorUsability(ARAnchorUsabilityReason.confidenceStale);
    }
    final uncertainties = [
      evidence.horizontalUncertaintyMeters,
      evidence.verticalUncertaintyMeters,
      evidence.headingUncertaintyDegrees,
    ];
    if (uncertainties.any((value) => value == null)) {
      return const ARAnchorUsability(
        ARAnchorUsabilityReason.uncertaintyUnknown,
      );
    }
    if (!evidence.supportsPrecisionSensitivePlacement(
      now: instant,
      maxAge: maxConfidenceAge,
      maxHorizontalUncertaintyMeters: maxHorizontalUncertaintyMeters,
      maxVerticalUncertaintyMeters: maxVerticalUncertaintyMeters,
      maxHeadingUncertaintyDegrees: maxHeadingUncertaintyDegrees,
    )) {
      return const ARAnchorUsability(
        ARAnchorUsabilityReason.uncertaintyExceeded,
      );
    }
    return const ARAnchorUsability(ARAnchorUsabilityReason.usable);
  }

  Map<String, dynamic> toMap() => {
        'schemaVersion': 1,
        'id': id,
        'provider': provider,
        'providerAnchorId': providerAnchorId,
        'sessionId': sessionId,
        'frameId': frameId,
        'persistence': persistence.name,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'observedAt': observedAt.toIso8601String(),
        'expiresAt': expiresAt?.toIso8601String(),
        'pose': pose?.toMap(),
        'confidence': confidence?.toMap(),
      };

  factory ARAnchorLifecycle.fromMap(Map<dynamic, dynamic> map) {
    return ARAnchorLifecycle(
      id: map['id'] as String,
      provider: map['provider'] as String,
      providerAnchorId: map['providerAnchorId'] as String,
      sessionId: map['sessionId'] as String,
      frameId: map['frameId'] as String,
      persistence: _readEnum(
        ARAnchorPersistenceScope.values,
        map['persistence'],
        ARAnchorPersistenceScope.sessionOnly,
      ),
      status: _readEnum(
        ARAnchorLifecycleStatus.values,
        map['status'],
        ARAnchorLifecycleStatus.invalid,
      ),
      createdAt: DateTime.parse(map['createdAt'] as String),
      observedAt: DateTime.parse(map['observedAt'] as String),
      expiresAt: map['expiresAt'] == null
          ? null
          : DateTime.parse(map['expiresAt'] as String),
      pose: map['pose'] == null
          ? null
          : ARPose.fromMap(map['pose'] as Map),
      confidence: map['confidence'] == null
          ? null
          : ARSpatialConfidence.fromMap(map['confidence'] as Map),
    );
  }
}

/// Immutable outcome of an anchor usability assessment.
class ARAnchorUsability {
  const ARAnchorUsability(this.reason);

  final ARAnchorUsabilityReason reason;
  bool get isUsable => reason == ARAnchorUsabilityReason.usable;
}

void _requireText(String value, String name) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be blank.');
  }
}

T _readEnum<T extends Enum>(List<T> values, Object? name, T fallback) {
  if (name is! String) return fallback;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}
