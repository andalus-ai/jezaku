/// Signed calibration registry synchronization contracts and local revocation gate.
///
/// Cryptographic verification is deliberately injected: the host must verify
/// each event with an independently managed Ed25519 trust store before the
/// ledger advances its cursor. This package does not treat TLS or a JSON flag
/// as a substitute for signature verification.
enum ARCalibrationRegistrySyncAction { published, revoked }

class ARCalibrationRegistrySyncEvent {
  const ARCalibrationRegistrySyncEvent({
    required this.sequence,
    required this.eventId,
    required this.profileId,
    required this.version,
    required this.action,
    required this.actorId,
    required this.occurredAt,
    required this.evidenceDigest,
    required this.signingKeyId,
    required this.signature,
    this.reason,
  });

  final int sequence;
  final String eventId;
  final String profileId;
  final int version;
  final ARCalibrationRegistrySyncAction action;
  final String actorId;
  final DateTime occurredAt;
  final String? reason;
  final String evidenceDigest;
  final String signingKeyId;
  final String signature;

  bool get isValid =>
      sequence > 0 &&
      eventId.trim().isNotEmpty &&
      profileId.trim().isNotEmpty &&
      version > 0 &&
      actorId.trim().isNotEmpty &&
      evidenceDigest.toLowerCase().matchesHexSha256 &&
      signingKeyId.trim().isNotEmpty &&
      signature.trim().isNotEmpty &&
      (action != ARCalibrationRegistrySyncAction.revoked ||
          (reason != null && reason!.trim().isNotEmpty));
}

extension on String {
  bool get matchesHexSha256 =>
      RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(this);
}

class ARCalibrationRegistrySyncPage {
  ARCalibrationRegistrySyncPage({
    required this.nextCursor,
    required this.highWatermark,
    required this.hasMore,
    required List<ARCalibrationRegistrySyncEvent> events,
  }) : events = List.unmodifiable(events) {
    if (nextCursor < 0 || highWatermark < nextCursor ||
        (hasMore && events.isEmpty)) {
      throw ArgumentError('Calibration registry sync page cursor is invalid.');
    }
  }

  final int nextCursor;
  final int highWatermark;
  final bool hasMore;
  final List<ARCalibrationRegistrySyncEvent> events;
}

/// Verifies both event classes against the configured trust roots.
///
/// PUBLISHED signatures cover the raw SHA-256 digest bytes. REVOKED signatures
/// cover the JEZAKU-CALIBRATION-REVOKE-V2 attestation including the digest.
abstract interface class ARCalibrationRegistryEventVerifier {
  bool verify(ARCalibrationRegistrySyncEvent event);
}

class ARCalibrationRevocationTombstone {
  const ARCalibrationRevocationTombstone({
    required this.profileId,
    required this.version,
    required this.evidenceDigest,
    required this.sequence,
    required this.revokedAt,
    required this.reason,
    required this.signingKeyId,
  });

  final String profileId;
  final int version;
  final String evidenceDigest;
  final int sequence;
  final DateTime revokedAt;
  final String reason;
  final String signingKeyId;
}

enum ARCalibrationTrustDecision {
  trusted,
  revoked,
  synchronizationStale,
  clockInvalid,
  evidenceDigestMismatch,
}

/// Immutable revocation state. Persist the complete snapshot and cursor
/// atomically in the host's secure storage before exposing the new cursor.
class ARCalibrationRevocationLedger {
  ARCalibrationRevocationLedger({
    this.cursor = 0,
    this.lastSynchronizedAt,
    Map<String, ARCalibrationRevocationTombstone> tombstones = const {},
  }) : tombstones = Map.unmodifiable(tombstones) {
    if (cursor < 0) throw ArgumentError.value(cursor, 'cursor');
  }

  final int cursor;
  final DateTime? lastSynchronizedAt;
  final Map<String, ARCalibrationRevocationTombstone> tombstones;

  static String _key(String profileId, int version) => '$profileId#$version';

  ARCalibrationRevocationLedger applyPage(
    ARCalibrationRegistrySyncPage page, {
    required DateTime synchronizedAt,
    required ARCalibrationRegistryEventVerifier verifier,
  }) {
    final previousSynchronizedAt = lastSynchronizedAt;
    if (page.nextCursor < cursor || page.highWatermark < cursor ||
        synchronizedAt.isUtc == false ||
        (previousSynchronizedAt != null &&
            synchronizedAt.isBefore(previousSynchronizedAt))) {
      throw StateError('Calibration registry cursor or synchronization time regressed.');
    }
    var previousSequence = cursor;
    final nextTombstones = Map<String, ARCalibrationRevocationTombstone>.of(tombstones);
    for (final event in page.events) {
      if (!event.isValid || event.sequence <= previousSequence ||
          event.sequence > page.nextCursor) {
        throw StateError('Calibration registry event ordering or content is invalid.');
      }
      if (!verifier.verify(event)) {
        throw StateError('Calibration registry event signature is not trusted.');
      }
      previousSequence = event.sequence;
      if (event.action == ARCalibrationRegistrySyncAction.revoked) {
        final key = _key(event.profileId, event.version);
        final existing = nextTombstones[key];
        if (existing != null &&
            existing.evidenceDigest.toLowerCase() != event.evidenceDigest.toLowerCase()) {
          throw StateError('Revocation digest conflicts with an existing tombstone.');
        }
        nextTombstones[key] = ARCalibrationRevocationTombstone(
          profileId: event.profileId,
          version: event.version,
          evidenceDigest: event.evidenceDigest.toLowerCase(),
          sequence: event.sequence,
          revokedAt: event.occurredAt,
          reason: event.reason!,
          signingKeyId: event.signingKeyId,
        );
      }
    }
    if ((page.events.isEmpty && page.nextCursor != cursor) ||
        (page.events.isNotEmpty && previousSequence != page.nextCursor)) {
      throw StateError('Calibration registry page cursor does not match its events.');
    }
    return ARCalibrationRevocationLedger(
      cursor: page.nextCursor,
      lastSynchronizedAt: synchronizedAt,
      tombstones: nextTombstones,
    );
  }

  ARCalibrationTrustDecision evaluate({
    required String profileId,
    required int version,
    required String evidenceDigest,
    required DateTime now,
    required Duration maximumOfflineAge,
  }) {
    if (maximumOfflineAge <= Duration.zero || lastSynchronizedAt == null) {
      return ARCalibrationTrustDecision.synchronizationStale;
    }
    if (now.isUtc == false || lastSynchronizedAt!.isUtc == false ||
        now.isBefore(lastSynchronizedAt!)) {
      return ARCalibrationTrustDecision.clockInvalid;
    }
    if (now.difference(lastSynchronizedAt!) > maximumOfflineAge) {
      return ARCalibrationTrustDecision.synchronizationStale;
    }
    final tombstone = tombstones[_key(profileId, version)];
    if (tombstone == null) return ARCalibrationTrustDecision.trusted;
    if (tombstone.evidenceDigest.toLowerCase() != evidenceDigest.toLowerCase()) {
      return ARCalibrationTrustDecision.evidenceDigestMismatch;
    }
    return ARCalibrationTrustDecision.revoked;
  }
}
