package tech.kayys.jezaku.identity.admin;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Appends administrative audit evidence and its outbox reference in one database transaction.
 * The caller must already have authenticated the actor and resolved the target scope.
 */
@ApplicationScoped
public class AdminAuditWriter {
    private static final Set<String> SAFE_METADATA_KEYS = Set.of(
            "workflow", "policyDecision", "resourceKind", "changeVersion", "sourceService");

    @Inject
    DataSource dataSource;

    @Inject
    ObjectMapper objectMapper;

    public record AuditEvent(
            String actorSubjectId,
            String clientId,
            String action,
            String targetType,
            String targetId,
            String scopeType,
            String scopeId,
            String outcome,
            String reasonCode,
            String justification,
            String requestId,
            UUID approvalId,
            String policyVersion,
            Map<String, String> metadata) {
    }

    public record AppendResult(UUID eventId, Instant occurredAt) {
    }

    @Transactional(rollbackOn = Exception.class)
    public AppendResult append(AuditEvent input) {
        validate(input);
        Instant occurredAt = Instant.now();
        UUID eventId = UUID.randomUUID();
        UUID outboxId = UUID.randomUUID();
        Map<String, String> safeMetadata = safeMetadata(input.metadata());
        String metadataJson = serialize(safeMetadata);

        String auditSql = """
                INSERT INTO admin_audit_event (
                    event_id, schema_version, occurred_at, actor_subject_id, client_id,
                    action, target_type, target_id, scope_type, scope_id, outcome,
                    reason_code, justification, request_id, approval_id, policy_version, safe_metadata
                ) VALUES (?, 1, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, CAST(? AS jsonb))
                """;
        String outboxSql = """
                INSERT INTO admin_outbox_event (outbox_id, event_id, event_type, created_at, available_at)
                VALUES (?, ?, ?, ?, ?)
                """;

        try (Connection connection = dataSource.getConnection();
             PreparedStatement audit = connection.prepareStatement(auditSql);
             PreparedStatement outbox = connection.prepareStatement(outboxSql)) {
            audit.setObject(1, eventId);
            audit.setTimestamp(2, Timestamp.from(occurredAt));
            audit.setString(3, input.actorSubjectId());
            audit.setString(4, input.clientId());
            audit.setString(5, input.action());
            audit.setString(6, input.targetType());
            audit.setString(7, input.targetId());
            audit.setString(8, input.scopeType());
            audit.setString(9, input.scopeId());
            audit.setString(10, input.outcome());
            audit.setString(11, input.reasonCode());
            audit.setString(12, input.justification());
            audit.setString(13, input.requestId());
            audit.setObject(14, input.approvalId());
            audit.setString(15, input.policyVersion());
            audit.setString(16, metadataJson);
            audit.executeUpdate();

            outbox.setObject(1, outboxId);
            outbox.setObject(2, eventId);
            outbox.setString(3, "admin.audit.recorded");
            outbox.setTimestamp(4, Timestamp.from(occurredAt));
            outbox.setTimestamp(5, Timestamp.from(occurredAt));
            outbox.executeUpdate();
            return new AppendResult(eventId, occurredAt);
        } catch (SQLException exception) {
            throw new IllegalStateException("Unable to append administrative audit event", exception);
        }
    }

    private static void validate(AuditEvent event) {
        if (event == null) {
            throw new IllegalArgumentException("audit event is required");
        }
        require(event.actorSubjectId(), "actorSubjectId", 128);
        require(event.clientId(), "clientId", 100);
        require(event.action(), "action", 160);
        require(event.reasonCode(), "reasonCode", 100);
        require(event.policyVersion(), "policyVersion", 32);
        requireOptional(event.targetType(), "targetType", 100);
        requireOptional(event.targetId(), "targetId", 256);
        requireOptional(event.justification(), "justification", 500);
        requireOptional(event.requestId(), "requestId", 128);
        require(event.outcome(), "outcome", 16);
        if (!Set.of("ALLOWED", "DENIED", "FAILED").contains(event.outcome())) {
            throw new IllegalArgumentException("outcome must be ALLOWED, DENIED, or FAILED");
        }
        if (event.scopeType() == null) {
            if (event.scopeId() != null) {
                throw new IllegalArgumentException("scopeId requires scopeType");
            }
        } else {
            require(event.scopeType(), "scopeType", 24);
            if (!Set.of("PLATFORM", "TENANT", "JURISDICTION", "RESOURCE").contains(event.scopeType())) {
                throw new IllegalArgumentException("unsupported scopeType");
            }
            if ("PLATFORM".equals(event.scopeType())) {
                if (event.scopeId() != null) {
                    throw new IllegalArgumentException("PLATFORM scope must not have a scopeId");
                }
            } else {
                require(event.scopeId(), "scopeId", 256);
            }
        }
    }

    private static Map<String, String> safeMetadata(Map<String, String> metadata) {
        Map<String, String> safe = new LinkedHashMap<>();
        if (metadata == null) {
            return safe;
        }
        metadata.forEach((key, value) -> {
            if (SAFE_METADATA_KEYS.contains(key) && value != null
                    && value.matches("[A-Za-z0-9._:-]{1,120}")) {
                safe.put(key, value);
            }
        });
        return safe;
    }

    private String serialize(Map<String, String> metadata) {
        try {
            return objectMapper.writeValueAsString(metadata);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("Unable to serialize safe audit metadata", exception);
        }
    }

    private static void require(String value, String name, int maxLength) {
        if (value == null || value.isBlank() || value.length() > maxLength) {
            throw new IllegalArgumentException(name + " is required and must be at most " + maxLength + " characters");
        }
    }

    private static void requireOptional(String value, String name, int maxLength) {
        if (value != null && value.length() > maxLength) {
            throw new IllegalArgumentException(name + " must be at most " + maxLength + " characters");
        }
    }
}
