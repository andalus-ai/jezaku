package tech.kayys.jezaku.camera;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.BadRequestException;
import jakarta.ws.rs.NotFoundException;
import org.eclipse.microprofile.config.inject.ConfigProperty;

import javax.sql.DataSource;
import java.sql.*;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

/** Durable signed calibration package registry. Every lookup is exact and fail-closed. */
@ApplicationScoped
public class CalibrationProfileService {
    @Inject DataSource dataSource;
    @Inject ObjectMapper mapper;
    // Unset in development and tests: the properties are defined as empty strings, which Quarkus reads as missing
    // (a String with a default would fail at startup), so they are Optional and an empty value means "no keys".
    @ConfigProperty(name = "jezaku.camera.trusted-publisher-keys")
    Optional<String> publisherKeys;
    @ConfigProperty(name = "jezaku.camera.trusted-reviewer-keys")
    Optional<String> reviewerKeys;

    public record PublishRequest(
            String profileId, Integer version, String platformId, String deviceModelId,
            String cameraId, String lensId, String sensorFrameId, String cameraFrameId,
            String imageGeometryFingerprint, Instant calibratedAt, Instant validUntil,
            String evidenceDigest, String validationSessionId, String reviewerId,
            Instant reviewedAt, String reviewerKeyId, String reviewSignature,
            String publisherKeyId, String publisherSignature, String profilePayload) {}

    public record RevokeRequest(String reason, String publisherKeyId, String signature) {}

    public record ExactIdentity(String platformId, String deviceModelId, String cameraId,
            String lensId, String sensorFrameId, String cameraFrameId,
            String imageGeometryFingerprint) {}

    public record ProfilePackage(String profileId, int version, ExactIdentity identity,
            Instant calibratedAt, Instant validUntil, String evidenceDigest,
            String validationSessionId, String reviewerId, Instant reviewedAt,
            String publisherKeyId, String publisherSignature, String reviewerKeyId,
            String reviewSignature, String profilePayload) {}

    public record RegistryResult(String status, String profileId, int version, Instant occurredAt) {}
    public record RegistryEvent(String action, String actorId, Instant occurredAt, String reason, String evidenceDigest, String signingKeyId, String signature) {}
    public record SyncEvent(long sequence, UUID eventId, String profileId, int version,
            String action, String actorId, Instant occurredAt, String reason,
            String evidenceDigest, String signingKeyId, String signature) {}
    public record SyncPage(long nextCursor, long highWatermark, boolean hasMore,
            java.util.List<SyncEvent> events) {}

    @Transactional
    public RegistryResult publish(PublishRequest request, String actorId) {
        validate(request, actorId);
        CalibrationSignatureVerifier trust = trust();
        byte[] digest = CalibrationSignatureVerifier.sha256(request.profilePayload());
        String actualDigest = CalibrationSignatureVerifier.hex(digest);
        if (!actualDigest.equalsIgnoreCase(request.evidenceDigest())) {
            throw new BadRequestException("Profile payload digest does not match evidenceDigest");
        }
        if (!trust.hasIndependentPublisherAndReviewerKeys(request.publisherKeyId(), request.reviewerKeyId())) {
            throw new BadRequestException("Publisher and reviewer must be independent trust principals");
        }
        if (!trust.verifyPublisher(request.publisherKeyId(), digest, request.publisherSignature())) {
            throw new jakarta.ws.rs.ForbiddenException("Publisher signature is not trusted");
        }
        String reviewedAt = request.reviewedAt().toString();
        String attestation = CalibrationSignatureVerifier.reviewAttestation(
                request.profileId(), request.version(), request.platformId(), request.deviceModelId(),
                request.cameraId(), request.lensId(), request.sensorFrameId(), request.cameraFrameId(),
                request.imageGeometryFingerprint(), request.calibratedAt().toString(),
                request.validUntil().toString(), actualDigest, request.validationSessionId(),
                request.reviewerId(), reviewedAt);
        if (!trust.verifyReviewer(request.reviewerKeyId(), attestation, request.reviewSignature())) {
            throw new jakarta.ws.rs.ForbiddenException("Independent reviewer approval signature is invalid");
        }
        JsonNode payload;
        try {
            payload = mapper.readTree(request.profilePayload());
            if (payload == null || !payload.isObject()) throw new IllegalArgumentException();
        } catch (Exception exception) {
            throw new BadRequestException("profilePayload must be a JSON object");
        }

        Instant now = Instant.now();
        String sql = """
                INSERT INTO camera_calibration_profile (
                    profile_id, profile_version, platform_id, device_model_id, camera_id, lens_id,
                    sensor_frame_id, camera_frame_id, image_geometry_fingerprint, calibrated_at,
                    valid_until, evidence_digest, validation_session_id, reviewer_id, reviewed_at,
                    reviewer_key_id, review_signature, publisher_key_id, publisher_signature,
                    profile_payload, status, published_at, published_by
                  ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'ACTIVE', ?, ?)
                """;
        try (Connection connection = dataSource.getConnection()) {
            try (PreparedStatement lock = connection.prepareStatement(
                    "SELECT pg_advisory_xact_lock(hashtext(?))")) {
                lock.setString(1, request.profileId());
                try (ResultSet ignored = lock.executeQuery()) {
                    ignored.next();
                }
            }
            try (PreparedStatement latest = connection.prepareStatement(
                    "SELECT COALESCE(MAX(profile_version), 0) FROM camera_calibration_profile WHERE profile_id=?")) {
                latest.setString(1, request.profileId());
                try (ResultSet row = latest.executeQuery()) {
                    row.next();
                    if (request.version() <= row.getInt(1)) {
                        throw conflict("Profile versions must increase monotonically");
                    }
                }
            }
            try (PreparedStatement statement = connection.prepareStatement(sql)) {
            int i = 1;
            statement.setString(i++, request.profileId()); statement.setInt(i++, request.version());
            statement.setString(i++, request.platformId()); statement.setString(i++, request.deviceModelId());
            statement.setString(i++, request.cameraId()); statement.setString(i++, request.lensId());
            statement.setString(i++, request.sensorFrameId()); statement.setString(i++, request.cameraFrameId());
            statement.setString(i++, request.imageGeometryFingerprint());
            statement.setTimestamp(i++, Timestamp.from(request.calibratedAt()));
            statement.setTimestamp(i++, Timestamp.from(request.validUntil()));
            statement.setString(i++, actualDigest); statement.setString(i++, request.validationSessionId());
            statement.setString(i++, request.reviewerId()); statement.setTimestamp(i++, Timestamp.from(request.reviewedAt()));
            statement.setString(i++, request.reviewerKeyId()); statement.setString(i++, request.reviewSignature());
            statement.setString(i++, request.publisherKeyId()); statement.setString(i++, request.publisherSignature());
            statement.setString(i++, request.profilePayload()); statement.setTimestamp(i++, Timestamp.from(now));
            statement.setString(i, actorId);
            statement.executeUpdate();
            appendEvent(connection, request.profileId(), request.version(), "PUBLISHED",
                    actorId, now, null, actualDigest, request.publisherKeyId(), request.publisherSignature());
            return new RegistryResult("ACTIVE", request.profileId(), request.version(), now);
            }
        } catch (SQLException exception) {
            if ("23505".equals(exception.getSQLState())) {
                throw conflict("Profile version exists or an exact identity already has an active profile");
            }
            throw new IllegalStateException("Unable to publish calibration profile", exception);
        }
    }

    public ProfilePackage resolve(ExactIdentity identity, Instant now, long maxCalibrationAgeSeconds) {
        validateIdentity(identity);
        if (now == null || maxCalibrationAgeSeconds < 1 || maxCalibrationAgeSeconds > 315_360_000L)
            throw new BadRequestException("now and maxCalibrationAgeSeconds (1..315360000) are required");
        String sql = """
                SELECT profile_id, profile_version, platform_id, device_model_id, camera_id, lens_id,
                       sensor_frame_id, camera_frame_id, image_geometry_fingerprint, calibrated_at,
                       valid_until, evidence_digest, validation_session_id, reviewer_id, reviewed_at,
                       publisher_key_id, publisher_signature, reviewer_key_id, review_signature, profile_payload
                FROM camera_calibration_profile
                WHERE platform_id=? AND device_model_id=? AND camera_id=? AND lens_id=?
                  AND sensor_frame_id=? AND camera_frame_id=? AND image_geometry_fingerprint=?
                  AND status='ACTIVE' AND calibrated_at <= ? AND valid_until > ? AND calibrated_at >= ?
                """;
        try (Connection connection = dataSource.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            bindIdentity(statement, identity);
            statement.setTimestamp(8, Timestamp.from(now));
            statement.setTimestamp(9, Timestamp.from(now));
            statement.setTimestamp(10, Timestamp.from(now.minusSeconds(maxCalibrationAgeSeconds)));
            try (ResultSet row = statement.executeQuery()) {
                if (!row.next()) throw new NotFoundException("No active calibration profile for exact device identity");
                ProfilePackage result = new ProfilePackage(
                        row.getString(1), row.getInt(2),
                        new ExactIdentity(row.getString(3), row.getString(4), row.getString(5),
                                row.getString(6), row.getString(7), row.getString(8), row.getString(9)),
                        row.getTimestamp(10).toInstant(), row.getTimestamp(11).toInstant(),
                        row.getString(12), row.getString(13), row.getString(14),
                        row.getTimestamp(15).toInstant(), row.getString(16), row.getString(17),
                        row.getString(18), row.getString(19), row.getString(20));
                if (row.next()) throw new IllegalStateException("Exact active calibration identity is ambiguous");
                return result;
            }
        } catch (SQLException exception) {
            throw new IllegalStateException("Unable to resolve calibration profile", exception);
        }
    }

    /**
     * Ordered global event feed. Cursors are opaque monotonic sequence positions;
     * consumers must not assume sequence values are contiguous after transaction rollbacks.
     */
    public SyncPage sync(long afterSequence, int limit) {
        if (afterSequence < 0 || limit < 1 || limit > 500) {
            throw new BadRequestException("afterSequence must be non-negative and limit must be 1..500");
        }
        try (Connection connection = dataSource.getConnection()) {
            long highWatermark;
            try (PreparedStatement watermark = connection.prepareStatement(
                    "SELECT COALESCE(MAX(event_sequence), 0) FROM camera_calibration_registry_event");
                 ResultSet row = watermark.executeQuery()) {
                row.next();
                highWatermark = row.getLong(1);
            }
            try (PreparedStatement statement = connection.prepareStatement("""
                    SELECT event_sequence, event_id, profile_id, profile_version, action,
                           actor_id, occurred_at, reason, evidence_digest, signing_key_id, signature
                    FROM camera_calibration_registry_event
                    WHERE event_sequence > ?
                    ORDER BY event_sequence ASC
                    LIMIT ?
                    """)) {
                statement.setLong(1, afterSequence);
                statement.setInt(2, limit + 1);
                try (ResultSet rows = statement.executeQuery()) {
                    java.util.List<SyncEvent> events = new java.util.ArrayList<>();
                    while (rows.next()) {
                        events.add(new SyncEvent(rows.getLong(1), rows.getObject(2, UUID.class),
                                rows.getString(3), rows.getInt(4), rows.getString(5),
                                rows.getString(6), rows.getTimestamp(7).toInstant(),
                                rows.getString(8), rows.getString(9), rows.getString(10),
                                rows.getString(11)));
                    }
                    boolean hasMore = events.size() > limit;
                    if (hasMore) events.remove(events.size() - 1);
                    long nextCursor = events.isEmpty() ? afterSequence
                            : events.get(events.size() - 1).sequence();
                    highWatermark = Math.max(highWatermark, nextCursor);
                    return new SyncPage(nextCursor, highWatermark, hasMore,
                            java.util.List.copyOf(events));
                }
            }
        } catch (SQLException exception) {
            throw new IllegalStateException("Unable to synchronize calibration registry events", exception);
        }
    }

    public java.util.List<RegistryEvent> history(String profileId, int version) {
        require(profileId, "profileId", 128);
        if (version < 1) throw new BadRequestException("version must be positive");
        String sql = """
                SELECT action, actor_id, occurred_at, reason, evidence_digest, signing_key_id, signature
                FROM camera_calibration_registry_event
                WHERE profile_id=? AND profile_version=?
                ORDER BY occurred_at ASC, event_id ASC
                """;
        try (Connection connection = dataSource.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, profileId);
            statement.setInt(2, version);
            try (ResultSet rows = statement.executeQuery()) {
                java.util.List<RegistryEvent> events = new java.util.ArrayList<>();
                while (rows.next()) events.add(new RegistryEvent(rows.getString(1), rows.getString(2),
                        rows.getTimestamp(3).toInstant(), rows.getString(4), rows.getString(5), rows.getString(6), rows.getString(7)));
                if (events.isEmpty()) throw new NotFoundException("Calibration profile history not found");
                return java.util.List.copyOf(events);
            }
        } catch (SQLException exception) {
            throw new IllegalStateException("Unable to read calibration registry history", exception);
        }
    }

    @Transactional
    public RegistryResult revoke(String profileId, int version, RevokeRequest request, String actorId) {
        if (version < 1 || request == null
                || request.reason() == null || request.reason().isBlank()
                || request.reason().length() > 500 || request.reason().contains("|")
                || request.publisherKeyId() == null || request.publisherKeyId().isBlank()
                || actorId == null || actorId.isBlank() || actorId.contains("|")) {
            throw new BadRequestException("A profile version, actor and bounded revocation reason are required");
        }
        require(profileId, "profileId", 128);
        Instant now = Instant.now();
        try (Connection connection = dataSource.getConnection()) {
            String digest;
            try (PreparedStatement lookup = connection.prepareStatement("""
                    SELECT evidence_digest FROM camera_calibration_profile
                    WHERE profile_id=? AND profile_version=? AND status='ACTIVE'
                    """)) {
                lookup.setString(1, profileId);
                lookup.setInt(2, version);
                try (ResultSet row = lookup.executeQuery()) {
                    if (!row.next()) throw new NotFoundException("Active calibration profile version not found");
                    digest = row.getString(1);
                }
            }
            CalibrationSignatureVerifier trust = trust();
            String attestation = String.join("|", "JEZAKU-CALIBRATION-REVOKE-V2",
                    profileId, Integer.toString(version), digest.toLowerCase(),
                    request.reason().trim(), actorId);
            if (!trust.verifyPublisher(request.publisherKeyId(),
                    attestation.getBytes(java.nio.charset.StandardCharsets.UTF_8), request.signature())) {
                throw new jakarta.ws.rs.ForbiddenException("Revocation signature is not trusted");
            }
            try (PreparedStatement update = connection.prepareStatement("""
                    UPDATE camera_calibration_profile SET status='REVOKED', revoked_at=?,
                        revoked_by=?, revocation_reason=?
                    WHERE profile_id=? AND profile_version=? AND status='ACTIVE'
                      AND evidence_digest=?
                    """)) {
                update.setTimestamp(1, Timestamp.from(now)); update.setString(2, actorId);
                update.setString(3, request.reason().trim()); update.setString(4, profileId);
                update.setInt(5, version); update.setString(6, digest);
                if (update.executeUpdate() != 1) {
                    throw conflict("Calibration profile changed while revocation was being verified");
                }
            }
            appendEvent(connection, profileId, version, "REVOKED", actorId, now,
                    request.reason().trim(), digest, request.publisherKeyId(), request.signature());
            return new RegistryResult("REVOKED", profileId, version, now);
        } catch (SQLException exception) {
            throw new IllegalStateException("Unable to revoke calibration profile", exception);
        }
    }

    private void appendEvent(Connection connection, String profileId, int version, String action,
            String actorId, Instant at, String reason, String digest, String signingKeyId, String signature) throws SQLException {
        try (PreparedStatement event = connection.prepareStatement("""
                INSERT INTO camera_calibration_registry_event
                    (event_id, profile_id, profile_version, action, actor_id, occurred_at, reason, evidence_digest, signing_key_id, signature)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """)) {
            event.setObject(1, UUID.randomUUID()); event.setString(2, profileId);
            event.setInt(3, version); event.setString(4, action); event.setString(5, actorId);
            event.setTimestamp(6, Timestamp.from(at)); event.setString(7, reason);
            event.setString(8, digest); event.setString(9, signingKeyId); event.setString(10, signature); event.executeUpdate();
        }
    }

    private static jakarta.ws.rs.WebApplicationException conflict(String message) {
        return new jakarta.ws.rs.WebApplicationException(
                message, jakarta.ws.rs.core.Response.Status.CONFLICT);
    }

    private CalibrationSignatureVerifier trust() {
        return new CalibrationSignatureVerifier(publisherKeys.orElse(""), reviewerKeys.orElse(""));
    }

    private static void bindIdentity(PreparedStatement statement, ExactIdentity identity) throws SQLException {
        statement.setString(1, identity.platformId()); statement.setString(2, identity.deviceModelId());
        statement.setString(3, identity.cameraId()); statement.setString(4, identity.lensId());
        statement.setString(5, identity.sensorFrameId()); statement.setString(6, identity.cameraFrameId());
        statement.setString(7, identity.imageGeometryFingerprint());
    }

    private static void validateIdentity(ExactIdentity identity) {
        if (identity == null) throw new BadRequestException("Exact device identity is required");
        require(identity.platformId(), "platformId", 64); require(identity.deviceModelId(), "deviceModelId", 160);
        require(identity.cameraId(), "cameraId", 128); require(identity.lensId(), "lensId", 128);
        require(identity.sensorFrameId(), "sensorFrameId", 160); require(identity.cameraFrameId(), "cameraFrameId", 160);
        require(identity.imageGeometryFingerprint(), "imageGeometryFingerprint", 256);
    }

    private static void validate(PublishRequest request, String actorId) {
        if (request == null) throw new BadRequestException("Request body is required");
        require(request.profileId(), "profileId", 128);
        if (request.version() == null || request.version() < 1) throw new BadRequestException("version must be positive");
        validateIdentity(new ExactIdentity(request.platformId(), request.deviceModelId(), request.cameraId(),
                request.lensId(), request.sensorFrameId(), request.cameraFrameId(), request.imageGeometryFingerprint()));
        require(request.validationSessionId(), "validationSessionId", 128);
        require(request.reviewerId(), "reviewerId", 128); require(request.reviewerKeyId(), "reviewerKeyId", 128);
        require(request.publisherKeyId(), "publisherKeyId", 128);
        require(request.evidenceDigest(), "evidenceDigest", 64);
        require(request.reviewSignature(), "reviewSignature", 1024);
        require(request.publisherSignature(), "publisherSignature", 1024);
        require(request.profilePayload(), "profilePayload", 1_000_000);
        if (!request.evidenceDigest().matches("(?i)[a-f0-9]{64}")
                || !CalibrationSignatureVerifier.isMicrosecondAligned(request.calibratedAt())
                || !CalibrationSignatureVerifier.isMicrosecondAligned(request.validUntil())
                || !CalibrationSignatureVerifier.isMicrosecondAligned(request.reviewedAt())
                || !request.validUntil().isAfter(request.calibratedAt())
                || request.reviewedAt().isBefore(request.calibratedAt())
                || request.reviewedAt().isAfter(Instant.now().plusSeconds(300))
                || request.calibratedAt().isAfter(Instant.now())
                || !request.validUntil().isAfter(Instant.now())
                || !request.validUntil().isAfter(request.reviewedAt())
                || actorId == null || actorId.isBlank() || actorId.contains("|")) {
            throw new BadRequestException("Calibration validity, digest, review timestamp or actor is invalid");
        }
    }

    private static void require(String value, String name, int max) {
        if (value == null || value.isBlank() || value.length() > max || value.contains("|")) {
            throw new BadRequestException(name + " is required and must be at most " + max + " characters");
        }
    }
}
