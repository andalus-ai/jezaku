package tech.kayys.jezaku.messaging;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Instance;
import jakarta.enterprise.inject.Typed;
import jakarta.inject.Inject;
import tech.kayys.jezaku.messaging.MessagingDtos.GeoPoint;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.sql.Types;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/**
 * PostgreSQL store for messaging. Selected instead of the in-memory store when the datasource is active (see
 * {@link MessagingRepositoryProducer}); the schema is created by the Flyway migrations of this module. Every statement
 * is parameterized and runs in its own auto-committed unit. Errors never carry SQL text or row content: messages and
 * thread participants are private.
 *
 * <p>The pipeline tables are written the way the in-memory store behaves: saving an outbox event, envelope or delivery
 * updates its mutable state (status, attempts, timestamps), a delivery that was acknowledged is never set back to
 * ready, and fanning the same outbox event out to the same recipient twice stores one envelope.
 */
@ApplicationScoped
@Typed(JdbcMessagingRepository.class)
public class JdbcMessagingRepository implements MessagingRepository {
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final TypeReference<List<String>> STRINGS = new TypeReference<>() { };
    private static final TypeReference<Map<String, Object>> OBJECT = new TypeReference<>() { };

    private static final String THREAD_COLUMNS =
            "thread_id, thread_type, target_type, target_id, title, participant_ids::text AS participant_ids, "
                    + "status, created_at, updated_at";
    private static final String MESSAGE_COLUMNS =
            "message_id, thread_id, sender_id, body, media_ids::text AS media_ids, position_latitude, "
                    + "position_longitude, position_altitude_meters, status, created_at, updated_at";
    private static final String OUTBOX_COLUMNS =
            "outbox_id, aggregate_type, aggregate_id, event_type, payload::text AS payload, status, attempts, "
                    + "created_at, next_attempt_at, processed_at, updated_at, last_error";
    private static final String FANOUT_COLUMNS =
            "envelope_id, outbox_id, thread_id, recipient_user_id, event_type, "
                    + "delivery_targets::text AS delivery_targets, payload::text AS payload, status, attempts, "
                    + "created_at, next_attempt_at, delivered_at, updated_at, last_error";
    private static final String DELIVERY_COLUMNS =
            "delivery_id, envelope_id, thread_id, recipient_user_id, delivery_target, event_type, "
                    + "payload::text AS payload, status, created_at, acknowledged_at, updated_at";

    private static final String OUTBOX_ORDER = " ORDER BY next_attempt_at, created_at, outbox_id COLLATE \"C\"";
    private static final String FANOUT_ORDER =
            " ORDER BY next_attempt_at, created_at, recipient_user_id COLLATE \"C\", envelope_id COLLATE \"C\"";

    @Inject
    Instance<DataSource> dataSource;

    // ---- threads

    @Override
    public void saveThread(ThreadRecord thread) {
        update("INSERT INTO messaging_threads (thread_id, thread_type, target_type, target_id, title, participant_ids, "
                + "status, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?::jsonb, ?, ?, ?) "
                + "ON CONFLICT (thread_id) DO UPDATE SET title = EXCLUDED.title, "
                + "participant_ids = EXCLUDED.participant_ids, status = EXCLUDED.status, "
                + "updated_at = EXCLUDED.updated_at", "save a thread",
                thread.threadId(), thread.threadType(), thread.targetType(), thread.targetId(), thread.title(),
                json(thread.participantIds()), thread.status(), ts(thread.createdAt()), ts(thread.updatedAt()));
    }

    @Override
    public ThreadRecord findThreadById(String threadId) {
        List<ThreadRecord> found = query("SELECT " + THREAD_COLUMNS + " FROM messaging_threads WHERE thread_id = ?",
                "read a thread", JdbcMessagingRepository::thread, threadId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public List<ThreadRecord> findActiveThreadsByParticipant(String userId) {
        return query("SELECT " + THREAD_COLUMNS + " FROM messaging_threads WHERE status = 'active' "
                + "AND participant_ids @> jsonb_build_array(?::text) "
                + "ORDER BY updated_at DESC, thread_id COLLATE \"C\"", "list a user's threads",
                JdbcMessagingRepository::thread, userId);
    }

    @Override
    public ThreadRecord findActiveContextThread(String targetType, String targetId) {
        List<ThreadRecord> found = query("SELECT " + THREAD_COLUMNS + " FROM messaging_threads WHERE status = 'active' "
                + "AND target_type = ? AND target_id = ? ORDER BY created_at, thread_id COLLATE \"C\" LIMIT 1",
                "read a context thread", JdbcMessagingRepository::thread, targetType, targetId);
        return found.isEmpty() ? null : found.get(0);
    }

    // ---- messages

    @Override
    public void saveMessage(MessageRecord message) {
        GeoPoint position = message.position();
        update("INSERT INTO messaging_messages (message_id, thread_id, sender_id, body, media_ids, position_latitude, "
                + "position_longitude, position_altitude_meters, status, created_at, updated_at) "
                + "VALUES (?, ?, ?, ?, ?::jsonb, ?, ?, ?, ?, ?, ?) ON CONFLICT (message_id) DO UPDATE SET "
                + "status = EXCLUDED.status, updated_at = EXCLUDED.updated_at", "save a message",
                message.messageId(), message.threadId(), message.senderId(), message.body(),
                json(message.mediaIds()),
                position == null ? new Null(Types.DOUBLE) : position.latitude(),
                position == null ? new Null(Types.DOUBLE) : position.longitude(),
                position == null || position.altitudeMeters() == null
                        ? new Null(Types.DOUBLE) : position.altitudeMeters(),
                message.status(), ts(message.createdAt()), ts(message.updatedAt()));
    }

    @Override
    public MessageRecord findMessageById(String messageId) {
        List<MessageRecord> found = query("SELECT " + MESSAGE_COLUMNS + " FROM messaging_messages WHERE message_id = ?",
                "read a message", JdbcMessagingRepository::message, messageId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public List<MessageRecord> findActiveMessagesByThread(String threadId) {
        return query("SELECT " + MESSAGE_COLUMNS + " FROM messaging_messages WHERE thread_id = ? "
                + "AND status = 'active' ORDER BY created_at, message_id COLLATE \"C\"", "list messages",
                JdbcMessagingRepository::message, threadId);
    }

    @Override
    public MessageRecord findLatestActiveMessage(String threadId) {
        List<MessageRecord> found = query("SELECT " + MESSAGE_COLUMNS + " FROM messaging_messages "
                + "WHERE thread_id = ? AND status = 'active' "
                + "ORDER BY created_at DESC, message_id COLLATE \"C\" DESC LIMIT 1", "read the latest message",
                JdbcMessagingRepository::message, threadId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public int countUnreadMessages(String threadId, String userId, Instant after) {
        return count("SELECT count(*) FROM messaging_messages WHERE thread_id = ? AND status = 'active' "
                + "AND sender_id <> ? AND created_at > ?", "count unread messages", threadId, userId, ts(after));
    }

    // ---- read state, mutes, activity

    @Override
    public void saveReadReceipt(String threadId, String userId, Instant lastReadAt) {
        update("INSERT INTO messaging_read_receipts (thread_id, user_id, last_read_at) VALUES (?, ?, ?) "
                + "ON CONFLICT (thread_id, user_id) DO UPDATE SET last_read_at = EXCLUDED.last_read_at",
                "save a read receipt", threadId, userId, ts(lastReadAt));
    }

    @Override
    public Instant findReadReceiptAt(String threadId, String userId) {
        List<Instant> found = query("SELECT last_read_at FROM messaging_read_receipts WHERE thread_id = ? "
                + "AND user_id = ?", "read a read receipt", rows -> rows.getTimestamp(1).toInstant(), threadId, userId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public void saveMute(String threadId, String userId, boolean muted) {
        update("INSERT INTO messaging_mutes (thread_id, user_id, muted, updated_at) VALUES (?, ?, ?, now()) "
                + "ON CONFLICT (thread_id, user_id) DO UPDATE SET muted = EXCLUDED.muted, "
                + "updated_at = EXCLUDED.updated_at", "save a mute", threadId, userId, muted);
    }

    @Override
    public boolean isMuted(String threadId, String userId) {
        return count("SELECT count(*) FROM messaging_mutes WHERE thread_id = ? AND user_id = ? AND muted",
                "read a mute", threadId, userId) > 0;
    }

    @Override
    public void saveActivity(MessagingActivityEvent activity) {
        update("INSERT INTO messaging_activity (activity_id, thread_id, actor_user_id, activity_type, target_id, "
                + "detail, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)", "save thread activity",
                activity.activityId(), activity.threadId(), activity.actorUserId(), activity.activityType(),
                activity.targetId() == null ? "" : activity.targetId(),
                activity.detail() == null ? "" : activity.detail(), ts(activity.createdAt()));
    }

    @Override
    public List<MessagingActivityEvent> findActivityByThreadId(String threadId) {
        return query("SELECT activity_id, thread_id, actor_user_id, activity_type, target_id, detail, created_at "
                + "FROM messaging_activity WHERE thread_id = ? ORDER BY seq", "list thread activity",
                rows -> new MessagingActivityEvent(
                        rows.getString("activity_id"),
                        rows.getString("thread_id"),
                        rows.getString("actor_user_id"),
                        rows.getString("activity_type"),
                        rows.getString("target_id"),
                        rows.getString("detail"),
                        rows.getTimestamp("created_at").toInstant()),
                threadId);
    }

    // ---- outbox

    @Override
    public void saveOutboxEvent(MessagingOutboxEvent event) {
        update("INSERT INTO messaging_outbox (" + OUTBOX_COLUMNS.replace("payload::text AS payload", "payload")
                + ") VALUES (?, ?, ?, ?, ?::jsonb, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT (outbox_id) DO UPDATE SET "
                + "status = EXCLUDED.status, attempts = EXCLUDED.attempts, "
                + "next_attempt_at = EXCLUDED.next_attempt_at, processed_at = EXCLUDED.processed_at, "
                + "updated_at = EXCLUDED.updated_at, last_error = EXCLUDED.last_error", "save an outbox event",
                event.outboxId(), event.aggregateType(), event.aggregateId(), event.eventType(), json(event.payload()),
                event.status(), event.attempts(), ts(event.createdAt()), ts(event.nextAttemptAt()),
                event.processedAt() == null ? new Null(Types.TIMESTAMP_WITH_TIMEZONE) : ts(event.processedAt()),
                ts(event.updatedAt()), event.lastError() == null ? "" : event.lastError());
    }

    @Override
    public List<MessagingOutboxEvent> findOutboxEventsByStatus(String status) {
        return query("SELECT " + OUTBOX_COLUMNS + " FROM messaging_outbox WHERE status = ?" + OUTBOX_ORDER,
                "list outbox events", JdbcMessagingRepository::outbox, status);
    }

    @Override
    public List<MessagingOutboxEvent> findDispatchableOutboxEvents(Instant now, int limit) {
        if (limit <= 0) {
            return List.of();
        }
        return query("SELECT " + OUTBOX_COLUMNS + " FROM messaging_outbox WHERE status IN ('pending', 'failed') "
                + "AND next_attempt_at <= ?" + OUTBOX_ORDER + " LIMIT ?", "list dispatchable outbox events",
                JdbcMessagingRepository::outbox, ts(now), limit);
    }

    @Override
    public int countOutboxEventsByStatus(String status) {
        return count("SELECT count(*) FROM messaging_outbox WHERE status = ?", "count outbox events", status);
    }

    @Override
    public List<MessagingOutboxEvent> findAllOutboxEvents() {
        return query("SELECT " + OUTBOX_COLUMNS + " FROM messaging_outbox ORDER BY created_at, outbox_id COLLATE \"C\"",
                "list outbox events", JdbcMessagingRepository::outbox);
    }

    // ---- fan-out envelopes

    @Override
    public void saveFanoutEnvelope(MessagingFanoutEnvelope envelope) {
        // Existing envelope: only its delivery state changes.
        int updated = executeUpdate("UPDATE messaging_fanout_envelopes SET status = ?, attempts = ?, "
                + "next_attempt_at = ?, delivered_at = ?, updated_at = ?, last_error = ? WHERE envelope_id = ?",
                "save a fan-out envelope", envelope.status(), envelope.attempts(), ts(envelope.nextAttemptAt()),
                envelope.deliveredAt() == null ? new Null(Types.TIMESTAMP_WITH_TIMEZONE) : ts(envelope.deliveredAt()),
                ts(envelope.updatedAt()), envelope.lastError() == null ? "" : envelope.lastError(),
                envelope.envelopeId());
        if (updated == 0) {
            // New envelope. The same outbox event fanned out to the same recipient twice keeps the first envelope
            // (unique on outbox id and recipient), hence no conflict target.
            update("INSERT INTO messaging_fanout_envelopes (envelope_id, outbox_id, thread_id, recipient_user_id, "
                    + "event_type, delivery_targets, payload, status, attempts, created_at, next_attempt_at, "
                    + "delivered_at, updated_at, last_error) VALUES (?, ?, ?, ?, ?, ?::jsonb, ?::jsonb, ?, ?, ?, ?, "
                    + "?, ?, ?) ON CONFLICT DO NOTHING", "save a fan-out envelope",
                    envelope.envelopeId(), envelope.outboxId(), envelope.threadId(), envelope.recipientUserId(),
                    envelope.eventType(), json(envelope.deliveryTargets()), json(envelope.payload()),
                    envelope.status(), envelope.attempts(), ts(envelope.createdAt()), ts(envelope.nextAttemptAt()),
                    envelope.deliveredAt() == null
                            ? new Null(Types.TIMESTAMP_WITH_TIMEZONE) : ts(envelope.deliveredAt()),
                    ts(envelope.updatedAt()), envelope.lastError() == null ? "" : envelope.lastError());
        }
    }

    @Override
    public List<MessagingFanoutEnvelope> findDeliverableFanoutEnvelopes(Instant now, int limit) {
        if (limit <= 0) {
            return List.of();
        }
        return query("SELECT " + FANOUT_COLUMNS + " FROM messaging_fanout_envelopes "
                + "WHERE status IN ('queued', 'failed') AND next_attempt_at <= ?" + FANOUT_ORDER + " LIMIT ?",
                "list deliverable envelopes", JdbcMessagingRepository::fanout, ts(now), limit);
    }

    @Override
    public List<MessagingFanoutEnvelope> findFanoutEnvelopesByThreadId(String threadId) {
        return query("SELECT " + FANOUT_COLUMNS + " FROM messaging_fanout_envelopes WHERE thread_id = ? "
                + "ORDER BY created_at, recipient_user_id COLLATE \"C\", envelope_id COLLATE \"C\"",
                "list envelopes of a thread", JdbcMessagingRepository::fanout, threadId);
    }

    @Override
    public List<MessagingFanoutEnvelope> findFanoutEnvelopesByRecipient(String recipientUserId) {
        return query("SELECT " + FANOUT_COLUMNS + " FROM messaging_fanout_envelopes WHERE recipient_user_id = ? "
                + "ORDER BY created_at, envelope_id COLLATE \"C\"", "list envelopes of a recipient",
                JdbcMessagingRepository::fanout, recipientUserId);
    }

    @Override
    public List<MessagingFanoutEnvelope> findFanoutEnvelopesByStatus(String status) {
        return query("SELECT " + FANOUT_COLUMNS + " FROM messaging_fanout_envelopes WHERE status = ?" + FANOUT_ORDER,
                "list envelopes", JdbcMessagingRepository::fanout, status);
    }

    @Override
    public int countFanoutEnvelopesByStatus(String status) {
        return count("SELECT count(*) FROM messaging_fanout_envelopes WHERE status = ?", "count envelopes", status);
    }

    @Override
    public List<MessagingFanoutEnvelope> findAllFanoutEnvelopes() {
        return query("SELECT " + FANOUT_COLUMNS + " FROM messaging_fanout_envelopes "
                + "ORDER BY created_at, recipient_user_id COLLATE \"C\", envelope_id COLLATE \"C\"",
                "list envelopes", JdbcMessagingRepository::fanout);
    }

    // ---- per-target deliveries

    @Override
    public void saveFanoutTargetDelivery(MessagingFanoutTargetDelivery delivery) {
        // An acknowledged delivery is never set back to ready by a late retry.
        update("INSERT INTO messaging_fanout_target_deliveries (delivery_id, envelope_id, thread_id, "
                + "recipient_user_id, delivery_target, event_type, payload, status, created_at, acknowledged_at, "
                + "updated_at) VALUES (?, ?, ?, ?, ?, ?, ?::jsonb, ?, ?, ?, ?) ON CONFLICT (delivery_id) DO UPDATE "
                + "SET status = EXCLUDED.status, acknowledged_at = EXCLUDED.acknowledged_at, "
                + "updated_at = EXCLUDED.updated_at WHERE NOT (messaging_fanout_target_deliveries.status = "
                + "'acknowledged' AND EXCLUDED.status = 'ready')", "save a target delivery",
                delivery.deliveryId(), delivery.envelopeId(), delivery.threadId(), delivery.recipientUserId(),
                delivery.deliveryTarget(), delivery.eventType(), json(delivery.payload()), delivery.status(),
                ts(delivery.createdAt()),
                delivery.acknowledgedAt() == null
                        ? new Null(Types.TIMESTAMP_WITH_TIMEZONE) : ts(delivery.acknowledgedAt()),
                ts(delivery.updatedAt()));
    }

    @Override
    public MessagingFanoutTargetDelivery findFanoutTargetDeliveryById(String deliveryId) {
        List<MessagingFanoutTargetDelivery> found = query("SELECT " + DELIVERY_COLUMNS
                + " FROM messaging_fanout_target_deliveries WHERE delivery_id = ?", "read a target delivery",
                JdbcMessagingRepository::delivery, deliveryId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public List<MessagingFanoutTargetDelivery> findFanoutTargetDeliveriesByRecipient(String recipientUserId) {
        return query("SELECT " + DELIVERY_COLUMNS + " FROM messaging_fanout_target_deliveries "
                + "WHERE recipient_user_id = ? ORDER BY created_at, delivery_target COLLATE \"C\", "
                + "delivery_id COLLATE \"C\"", "list target deliveries", JdbcMessagingRepository::delivery,
                recipientUserId);
    }

    @Override
    public List<MessagingFanoutTargetDelivery> findFanoutTargetDeliveriesByRecipientAndTarget(
            String recipientUserId,
            String deliveryTarget) {
        return query("SELECT " + DELIVERY_COLUMNS + " FROM messaging_fanout_target_deliveries "
                + "WHERE recipient_user_id = ? AND delivery_target = ? ORDER BY created_at, "
                + "delivery_id COLLATE \"C\"", "list target deliveries", JdbcMessagingRepository::delivery,
                recipientUserId, deliveryTarget);
    }

    @Override
    public List<MessagingFanoutTargetDelivery> findReadyRealtimeTargetDeliveries(String recipientUserId, int limit) {
        if (limit <= 0) {
            return List.of();
        }
        return query("SELECT " + DELIVERY_COLUMNS + " FROM messaging_fanout_target_deliveries "
                + "WHERE recipient_user_id = ? AND delivery_target = 'realtime' AND status = 'ready' "
                + "ORDER BY created_at, delivery_id COLLATE \"C\" LIMIT ?", "list ready deliveries",
                JdbcMessagingRepository::delivery, recipientUserId, limit);
    }

    @Override
    public int countFanoutTargetDeliveries(String deliveryTarget, String status) {
        return count("SELECT count(*) FROM messaging_fanout_target_deliveries WHERE delivery_target = ? "
                + "AND status = ?", "count target deliveries", deliveryTarget, status);
    }

    @Override
    public List<MessagingFanoutTargetDelivery> findAllFanoutTargetDeliveries() {
        return query("SELECT " + DELIVERY_COLUMNS + " FROM messaging_fanout_target_deliveries ORDER BY created_at, "
                + "recipient_user_id COLLATE \"C\", delivery_target COLLATE \"C\", delivery_id COLLATE \"C\"",
                "list target deliveries", JdbcMessagingRepository::delivery);
    }

    // ---- row mapping

    private static ThreadRecord thread(ResultSet rows) throws SQLException {
        return new ThreadRecord(
                rows.getString("thread_id"),
                rows.getString("thread_type"),
                rows.getString("target_type"),
                rows.getString("target_id"),
                rows.getString("title"),
                read(rows.getString("participant_ids"), STRINGS),
                rows.getString("status"),
                rows.getTimestamp("created_at").toInstant(),
                rows.getTimestamp("updated_at").toInstant());
    }

    private static MessageRecord message(ResultSet rows) throws SQLException {
        double latitude = rows.getDouble("position_latitude");
        boolean hasPosition = !rows.wasNull();
        double longitude = rows.getDouble("position_longitude");
        double altitude = rows.getDouble("position_altitude_meters");
        Double altitudeMeters = rows.wasNull() ? null : altitude;
        return new MessageRecord(
                rows.getString("message_id"),
                rows.getString("thread_id"),
                rows.getString("sender_id"),
                rows.getString("body"),
                read(rows.getString("media_ids"), STRINGS),
                hasPosition ? new GeoPoint(latitude, longitude, altitudeMeters) : null,
                rows.getString("status"),
                rows.getTimestamp("created_at").toInstant(),
                rows.getTimestamp("updated_at").toInstant());
    }

    private static MessagingOutboxEvent outbox(ResultSet rows) throws SQLException {
        return new MessagingOutboxEvent(
                rows.getString("outbox_id"),
                rows.getString("aggregate_type"),
                rows.getString("aggregate_id"),
                rows.getString("event_type"),
                read(rows.getString("payload"), OBJECT),
                rows.getString("status"),
                rows.getInt("attempts"),
                rows.getTimestamp("created_at").toInstant(),
                rows.getTimestamp("next_attempt_at").toInstant(),
                instant(rows, "processed_at"),
                rows.getTimestamp("updated_at").toInstant(),
                rows.getString("last_error"));
    }

    private static MessagingFanoutEnvelope fanout(ResultSet rows) throws SQLException {
        return new MessagingFanoutEnvelope(
                rows.getString("envelope_id"),
                rows.getString("outbox_id"),
                rows.getString("thread_id"),
                rows.getString("recipient_user_id"),
                rows.getString("event_type"),
                read(rows.getString("delivery_targets"), STRINGS),
                read(rows.getString("payload"), OBJECT),
                rows.getString("status"),
                rows.getInt("attempts"),
                rows.getTimestamp("created_at").toInstant(),
                rows.getTimestamp("next_attempt_at").toInstant(),
                instant(rows, "delivered_at"),
                rows.getTimestamp("updated_at").toInstant(),
                rows.getString("last_error"));
    }

    private static MessagingFanoutTargetDelivery delivery(ResultSet rows) throws SQLException {
        return new MessagingFanoutTargetDelivery(
                rows.getString("delivery_id"),
                rows.getString("envelope_id"),
                rows.getString("thread_id"),
                rows.getString("recipient_user_id"),
                rows.getString("delivery_target"),
                rows.getString("event_type"),
                read(rows.getString("payload"), OBJECT),
                rows.getString("status"),
                rows.getTimestamp("created_at").toInstant(),
                instant(rows, "acknowledged_at"),
                rows.getTimestamp("updated_at").toInstant());
    }

    // ---- plumbing

    /** A typed SQL NULL parameter. */
    private record Null(int sqlType) { }

    @FunctionalInterface
    private interface RowMapper<T> {
        T map(ResultSet rows) throws SQLException;
    }

    private static Timestamp ts(Instant instant) {
        return Timestamp.from(instant);
    }

    private static Instant instant(ResultSet rows, String column) throws SQLException {
        Timestamp value = rows.getTimestamp(column);
        return value == null ? null : value.toInstant();
    }

    private static String json(Object value) {
        try {
            return JSON.writeValueAsString(value);
        } catch (JsonProcessingException exception) {
            // No content in the message: it could be a private payload.
            throw new IllegalStateException("The messaging store could not encode a value.");
        }
    }

    private static <T> T read(String value, TypeReference<T> type) {
        try {
            return JSON.readValue(value, type);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("The messaging store could not decode a stored value.");
        }
    }

    private static void bind(PreparedStatement statement, Object[] parameters) throws SQLException {
        for (int i = 0; i < parameters.length; i++) {
            Object parameter = parameters[i];
            if (parameter instanceof Null missing) {
                statement.setNull(i + 1, missing.sqlType());
            } else {
                statement.setObject(i + 1, parameter);
            }
        }
    }

    private <T> List<T> query(String sql, String operation, RowMapper<T> mapper, Object... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, parameters);
            try (ResultSet rows = statement.executeQuery()) {
                List<T> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(mapper.map(rows));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private int count(String sql, String operation, Object... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, parameters);
            try (ResultSet rows = statement.executeQuery()) {
                rows.next();
                return rows.getInt(1);
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private void update(String sql, String operation, Object... parameters) {
        executeUpdate(sql, operation, parameters);
    }

    private int executeUpdate(String sql, String operation, Object... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, parameters);
            return statement.executeUpdate();
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content.
        return new IllegalStateException("The messaging store could not " + operation + ".", exception);
    }
}
