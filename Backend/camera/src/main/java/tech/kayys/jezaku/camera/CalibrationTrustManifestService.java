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

/**
 * Stores opaque, offline-root-signed trust manifests. The service deliberately
 * does not own the offline root and therefore does not claim to verify its
 * signatures. Consumers must verify the exact canonical payload against an
 * independently pinned root before applying a manifest.
 */
@ApplicationScoped
public class CalibrationTrustManifestService {
    @Inject DataSource dataSource;
    @Inject ObjectMapper mapper;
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
        require(request.canonicalPayload(), "canonicalPayload", maxPayloadBytes);
        String[] lines = request.canonicalPayload().split("\\n", -1);
        if (lines.length < 6 || !lines[0].equals("JEZAKU-CALIBRATION-TRUST-MANIFEST-V1")
                || !lines[1].equals(Long.toString(request.generation()))
                || !lines[2].equals(request.issuedAt().toString())
                || !lines[3].equals(request.expiresAt().toString())
                || !lines[4].equals(request.rootKeyId())
                || java.util.Arrays.stream(lines).anyMatch(line -> line.contains("\\r"))) {
            throw new BadRequestException("Canonical payload header does not match manifest envelope");
        }
        try {
            JsonNode parsed = mapper.readTree(mapper.writeValueAsString(
                    java.util.Map.of("payload", request.canonicalPayload())));
            if (parsed == null || !parsed.isObject()) throw new IllegalArgumentException();
        } catch (Exception exception) {
            throw new BadRequestException("Canonical manifest payload is invalid");
        }
    }

    private static void require(String value, String name, int max) {
        if (value == null || value.isBlank() || value.length() > max
                || value.contains("|") || value.contains("\\n") || value.contains("\\r")) {
            throw new BadRequestException(name + " is required and must not contain delimiters");
        }
    }
}
