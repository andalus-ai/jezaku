package tech.kayys.jezaku.camera;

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

/**
 * Stores opaque, offline-root-signed trust manifests. The service deliberately
 * does not own the offline root and therefore does not claim to verify its
 * signatures. Consumers must verify the exact canonical payload against an
 * independently pinned root before applying a manifest.
 */
@ApplicationScoped
public class CalibrationTrustManifestService {
    @Inject DataSource dataSource;
    @ConfigProperty(name = "jezaku.camera.trust-manifest.max-payload-bytes", defaultValue = "262144")
    int maxPayloadBytes;

    public record PublishRequest(long generation, Instant issuedAt, Instant expiresAt,
            String rootKeyId, String signature, String canonicalPayload) {}
    public record ManifestPackage(long generation, Instant issuedAt, Instant expiresAt,
            String rootKeyId, String signature, String canonicalPayload,
            Instant publishedAt, String publishedBy) {}
    public record PublishResult(String status, long generation, Instant publishedAt) {}

    @Transactional
    public PublishResult publish(PublishRequest request, String actorId) {
        validate(request, actorId);
        Instant now = Instant.now();
        try (Connection connection = dataSource.getConnection()) {
            try (PreparedStatement lock = connection.prepareStatement(
                    "SELECT pg_advisory_xact_lock(hashtext(?))")) {
                lock.setString(1, "jezaku-calibration-trust-manifest-global");
                try (ResultSet ignored = lock.executeQuery()) { ignored.next(); }
            }
            try (PreparedStatement latest = connection.prepareStatement(
                    "SELECT COALESCE(MAX(generation), 0) FROM camera_calibration_trust_manifest");
                 ResultSet row = latest.executeQuery()) {
                row.next();
                if (request.generation() <= row.getLong(1)) {
                    throw new jakarta.ws.rs.WebApplicationException(
                            "Trust manifest generation must increase monotonically",
                            jakarta.ws.rs.core.Response.Status.CONFLICT);
                }
            }
            try (PreparedStatement insert = connection.prepareStatement("""
                    INSERT INTO camera_calibration_trust_manifest
                        (generation, issued_at, expires_at, root_key_id, signature,
                         canonical_payload, published_at, published_by)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                    """)) {
                insert.setLong(1, request.generation());
                insert.setTimestamp(2, Timestamp.from(request.issuedAt()));
                insert.setTimestamp(3, Timestamp.from(request.expiresAt()));
                insert.setString(4, request.rootKeyId());
                insert.setString(5, request.signature());
                insert.setString(6, request.canonicalPayload());
                insert.setTimestamp(7, Timestamp.from(now));
                insert.setString(8, actorId);
                insert.executeUpdate();
            }
            return new PublishResult("PUBLISHED", request.generation(), now);
        } catch (SQLException exception) {
            throw new IllegalStateException("Unable to publish calibration trust manifest", exception);
        }
    }

    public ManifestPackage latest() {
        return find("SELECT generation, issued_at, expires_at, root_key_id, signature, canonical_payload, published_at, published_by "
                + "FROM camera_calibration_trust_manifest ORDER BY generation DESC LIMIT 1", null);
    }

    public ManifestPackage generation(long generation) {
        if (generation < 1) throw new BadRequestException("generation must be positive");
        return find("SELECT generation, issued_at, expires_at, root_key_id, signature, canonical_payload, published_at, published_by "
                + "FROM camera_calibration_trust_manifest WHERE generation=?", generation);
    }

    private ManifestPackage find(String sql, Long generation) {
        try (Connection connection = dataSource.getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            if (generation != null) statement.setLong(1, generation);
            try (ResultSet row = statement.executeQuery()) {
                if (!row.next()) throw new NotFoundException("Calibration trust manifest not found");
                ManifestPackage result = new ManifestPackage(row.getLong(1),
                        row.getTimestamp(2).toInstant(), row.getTimestamp(3).toInstant(),
                        row.getString(4), row.getString(5), row.getString(6),
                        row.getTimestamp(7).toInstant(), row.getString(8));
                if (row.next()) throw new IllegalStateException("Trust manifest generation is ambiguous");
                return result;
            }
        } catch (SQLException exception) {
            throw new IllegalStateException("Unable to read calibration trust manifest", exception);
        }
    }

    private void validate(PublishRequest request, String actorId) {
        if (request == null || request.generation() < 1 || request.issuedAt() == null
                || request.expiresAt() == null || !request.issuedAt().isBefore(request.expiresAt())
                || request.issuedAt().isAfter(Instant.now().plusSeconds(300))
                || !request.expiresAt().isAfter(Instant.now())
                || actorId == null || actorId.isBlank() || actorId.contains("|")) {
            throw new BadRequestException("Manifest generation, validity window or publisher actor is invalid");
        }
        require(request.rootKeyId(), "rootKeyId", 128);
        require(request.signature(), "signature", 1024);
        if (maxPayloadBytes < 1) {
            throw new IllegalStateException("Trust manifest payload limit must be positive");
        }
        if (request.canonicalPayload() == null || request.canonicalPayload().isBlank()
                || request.canonicalPayload().getBytes(java.nio.charset.StandardCharsets.UTF_8).length
                        > maxPayloadBytes) {
            throw new BadRequestException("canonicalPayload is required and exceeds the configured byte limit");
        }
        String[] lines = request.canonicalPayload().split("\\n", -1);
        if (lines.length < 6 || !lines[0].equals("JEZAKU-CALIBRATION-TRUST-MANIFEST-V1")
                || !lines[1].equals(Long.toString(request.generation()))
                || !lines[4].equals(request.rootKeyId())
                || java.util.Arrays.stream(lines).anyMatch(line -> line.indexOf(13) >= 0)) {
            throw new BadRequestException("Canonical payload header does not match manifest envelope");
        }
        try {
            if (!Instant.parse(lines[2]).equals(request.issuedAt())
                    || !Instant.parse(lines[3]).equals(request.expiresAt())) {
                throw new BadRequestException("Canonical payload timestamps do not match manifest envelope");
            }
        } catch (java.time.format.DateTimeParseException exception) {
            throw new BadRequestException("Canonical payload timestamps are malformed");
        }
        String previousKeyId = null;
        for (int i = 5; i < lines.length; i++) {
            String[] fields = lines[i].split("\\|", -1);
            if (fields.length != 8 || fields[0].isBlank() || fields[1].isBlank()
                    || !java.util.Set.of("publisher", "reviewer").contains(fields[2])
                    || !java.util.Set.of("active", "retiring", "revoked").contains(fields[3])
                    || (previousKeyId != null && previousKeyId.compareTo(fields[0]) >= 0)) {
                throw new BadRequestException("Canonical manifest key rows are malformed or unsorted");
            }
            previousKeyId = fields[0];
            try {
                java.util.Base64.getDecoder().decode(fields[1]);
                Instant from = Instant.parse(fields[4]);
                Instant until = Instant.parse(fields[5]);
                if (!from.isBefore(until)) throw new IllegalArgumentException();
                if (!fields[6].isEmpty()) Instant.parse(fields[6]);
                if (!fields[7].isEmpty()) Instant.parse(fields[7]);
            } catch (RuntimeException exception) {
                throw new BadRequestException("Canonical manifest key validity is malformed");
            }
        }

    }

    private static void require(String value, String name, int max) {
        if (value == null || value.isBlank() || value.length() > max
                || value.contains("|") || value.indexOf(10) >= 0 || value.indexOf(13) >= 0) {
            throw new BadRequestException(name + " is required and must not contain delimiters");
        }
    }
}
