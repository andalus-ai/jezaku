package tech.kayys.jezaku.notifications;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Instance;
import jakarta.enterprise.inject.Typed;
import jakarta.inject.Inject;
import tech.kayys.jezaku.notifications.NotificationDtos.NotificationPreferences;

import javax.sql.DataSource;
import java.sql.Array;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * PostgreSQL store for notifications, devices, preferences and delivery history. Selected instead of the
 * in-memory store when the datasource is active (see {@link NotificationRepositoryProducer}). Every statement is
 * parameterized and runs in its own auto-committed unit: each repository call changes one row. Errors never
 * carry SQL text, push tokens or notification content.
 */
@ApplicationScoped
@Typed(JdbcNotificationRepository.class)
public class JdbcNotificationRepository implements NotificationRepository {
    private static final TypeReference<LinkedHashMap<String, String>> METADATA_TYPE = new TypeReference<>() {
    };
    private static final String NOTIFICATION_COLUMNS = """
            id, user_id, type, title, body, action_url, severity, requested_channels, delivery_channels, metadata,
            muted, read, created_at, read_at, expires_at""";
    private static final String DEVICE_COLUMNS = """
            id, user_id, platform, push_token, device_name, locale, app_version, enabled, created_at, updated_at""";
    private static final String EVENT_COLUMNS =
            "event_id, notification_id, user_id, channel, status, reason, created_at";

    @Inject
    Instance<DataSource> dataSource;

    @Inject
    ObjectMapper objectMapper;

    // ---- notifications -----------------------------------------------------------------------------------

    @Override
    public void saveNotification(NotificationRecord notification) {
        String sql = "INSERT INTO notification (" + NOTIFICATION_COLUMNS
                + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?::jsonb, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (id) DO UPDATE SET user_id = EXCLUDED.user_id, type = EXCLUDED.type, "
                + "title = EXCLUDED.title, body = EXCLUDED.body, action_url = EXCLUDED.action_url, "
                + "severity = EXCLUDED.severity, requested_channels = EXCLUDED.requested_channels, "
                + "delivery_channels = EXCLUDED.delivery_channels, metadata = EXCLUDED.metadata, "
                + "muted = EXCLUDED.muted, read = EXCLUDED.read, created_at = EXCLUDED.created_at, "
                + "read_at = EXCLUDED.read_at, expires_at = EXCLUDED.expires_at";
        execute("save a notification", sql, (connection, statement) -> {
            int i = 1;
            statement.setString(i++, notification.id());
            statement.setString(i++, notification.userId());
            statement.setString(i++, notification.type());
            statement.setString(i++, notification.title());
            statement.setString(i++, notification.body());
            statement.setString(i++, notification.actionUrl());
            statement.setString(i++, notification.severity());
            setTextArray(connection, statement, i++, notification.requestedChannels());
            setTextArray(connection, statement, i++, notification.deliveryChannels());
            statement.setString(i++, metadataJson(notification.metadata()));
            statement.setBoolean(i++, notification.muted());
            statement.setBoolean(i++, notification.read());
            statement.setTimestamp(i++, timestamp(notification.createdAt()));
            statement.setTimestamp(i++, timestamp(notification.readAt()));
            statement.setTimestamp(i, timestamp(notification.expiresAt()));
        });
    }

    @Override
    public NotificationRecord findNotificationById(String notificationId) {
        return queryOne("read a notification",
                "SELECT " + NOTIFICATION_COLUMNS + " FROM notification WHERE id = ?",
                statement -> statement.setString(1, notificationId),
                this::mapNotification);
    }

    @Override
    public List<NotificationRecord> findAllNotifications() {
        return queryList("list notifications",
                "SELECT " + NOTIFICATION_COLUMNS + " FROM notification ORDER BY created_at, id",
                statement -> {
                },
                this::mapNotification);
    }

    @Override
    public List<NotificationRecord> findNotificationsByUserId(String userId) {
        return queryList("list a user's notifications",
                "SELECT " + NOTIFICATION_COLUMNS + " FROM notification WHERE user_id = ? ORDER BY created_at, id",
                statement -> statement.setString(1, userId),
                this::mapNotification);
    }

    @Override
    public NotificationRecord findNotificationBySourceDelivery(String source, String deliveryId) {
        return queryOne("read a notification by delivery",
                "SELECT " + NOTIFICATION_COLUMNS + " FROM notification WHERE metadata ->> 'sourceDeliveryId' = ? "
                        + "AND metadata ->> 'source' = ? ORDER BY created_at, id LIMIT 1",
                statement -> {
                    statement.setString(1, deliveryId);
                    statement.setString(2, source);
                },
                this::mapNotification);
    }

    @Override
    public boolean deleteNotificationById(String notificationId) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement("DELETE FROM notification WHERE id = ?")) {
            statement.setString(1, notificationId);
            return statement.executeUpdate() > 0;
        } catch (SQLException exception) {
            throw failure("delete a notification", exception);
        }
    }

    // ---- devices -----------------------------------------------------------------------------------------

    @Override
    public void saveDevice(DeviceRecord device) {
        String sql = "INSERT INTO notification_device (" + DEVICE_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (id) DO UPDATE SET user_id = EXCLUDED.user_id, platform = EXCLUDED.platform, "
                + "push_token = EXCLUDED.push_token, device_name = EXCLUDED.device_name, "
                + "locale = EXCLUDED.locale, app_version = EXCLUDED.app_version, enabled = EXCLUDED.enabled, "
                + "created_at = EXCLUDED.created_at, updated_at = EXCLUDED.updated_at";
        execute("save a device", sql, (connection, statement) -> {
            int i = 1;
            statement.setString(i++, device.id());
            statement.setString(i++, device.userId());
            statement.setString(i++, device.platform());
            statement.setString(i++, device.pushToken());
            statement.setString(i++, device.deviceName());
            statement.setString(i++, device.locale());
            statement.setString(i++, device.appVersion());
            statement.setBoolean(i++, device.enabled());
            statement.setTimestamp(i++, timestamp(device.createdAt()));
            statement.setTimestamp(i, timestamp(device.updatedAt()));
        });
    }

    @Override
    public DeviceRecord findDeviceById(String deviceId) {
        return queryOne("read a device",
                "SELECT " + DEVICE_COLUMNS + " FROM notification_device WHERE id = ?",
                statement -> statement.setString(1, deviceId),
                JdbcNotificationRepository::mapDevice);
    }

    @Override
    public List<DeviceRecord> findAllDevices() {
        return queryList("list devices",
                "SELECT " + DEVICE_COLUMNS + " FROM notification_device ORDER BY created_at, id",
                statement -> {
                },
                JdbcNotificationRepository::mapDevice);
    }

    @Override
    public List<DeviceRecord> findDevicesByUserId(String userId) {
        return queryList("list a user's devices",
                "SELECT " + DEVICE_COLUMNS + " FROM notification_device WHERE user_id = ? ORDER BY created_at, id",
                statement -> statement.setString(1, userId),
                JdbcNotificationRepository::mapDevice);
    }

    // ---- preferences -------------------------------------------------------------------------------------

    @Override
    public void savePreferences(String userId, NotificationPreferences preferences) {
        String sql = "INSERT INTO notification_preferences (user_id, in_app_enabled, push_enabled, email_enabled, "
                + "quiet_hours_start, quiet_hours_end, muted_types) VALUES (?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (user_id) DO UPDATE SET in_app_enabled = EXCLUDED.in_app_enabled, "
                + "push_enabled = EXCLUDED.push_enabled, email_enabled = EXCLUDED.email_enabled, "
                + "quiet_hours_start = EXCLUDED.quiet_hours_start, quiet_hours_end = EXCLUDED.quiet_hours_end, "
                + "muted_types = EXCLUDED.muted_types";
        execute("save preferences", sql, (connection, statement) -> {
            statement.setString(1, userId);
            statement.setBoolean(2, preferences.inAppEnabled());
            statement.setBoolean(3, preferences.pushEnabled());
            statement.setBoolean(4, preferences.emailEnabled());
            statement.setString(5, preferences.quietHoursStart());
            statement.setString(6, preferences.quietHoursEnd());
            setTextArray(connection, statement, 7, preferences.mutedTypes());
        });
    }

    @Override
    public NotificationPreferences findPreferencesByUserId(String userId) {
        return queryOne("read preferences",
                "SELECT in_app_enabled, push_enabled, email_enabled, quiet_hours_start, quiet_hours_end, muted_types "
                        + "FROM notification_preferences WHERE user_id = ?",
                statement -> statement.setString(1, userId),
                rows -> new NotificationPreferences(
                        rows.getBoolean("in_app_enabled"),
                        rows.getBoolean("push_enabled"),
                        rows.getBoolean("email_enabled"),
                        rows.getString("quiet_hours_start"),
                        rows.getString("quiet_hours_end"),
                        textArray(rows, "muted_types")));
    }

    // ---- delivery history --------------------------------------------------------------------------------

    @Override
    public void saveDeliveryEvent(NotificationDeliveryEvent event) {
        String sql = "INSERT INTO notification_delivery_event (" + EVENT_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (event_id) DO NOTHING";
        execute("save a delivery event", sql, (connection, statement) -> {
            statement.setString(1, event.eventId());
            statement.setString(2, event.notificationId());
            statement.setString(3, event.userId());
            statement.setString(4, event.channel());
            statement.setString(5, event.status());
            statement.setString(6, event.reason());
            statement.setTimestamp(7, timestamp(event.createdAt()));
        });
    }

    @Override
    public List<NotificationDeliveryEvent> findDeliveryEventsByNotificationId(String notificationId) {
        return queryList("read delivery events",
                "SELECT " + EVENT_COLUMNS + " FROM notification_delivery_event WHERE notification_id = ? "
                        + "ORDER BY seq",
                statement -> statement.setString(1, notificationId),
                rows -> new NotificationDeliveryEvent(
                        rows.getString("event_id"),
                        rows.getString("notification_id"),
                        rows.getString("user_id"),
                        rows.getString("channel"),
                        rows.getString("status"),
                        rows.getString("reason"),
                        instant(rows, "created_at")));
    }

    // ---- plumbing ----------------------------------------------------------------------------------------

    @FunctionalInterface
    private interface Binder {
        void bind(Connection connection, PreparedStatement statement) throws SQLException;
    }

    @FunctionalInterface
    private interface ParameterSetter {
        void set(PreparedStatement statement) throws SQLException;
    }

    @FunctionalInterface
    private interface RowMapper<T> {
        T map(ResultSet rows) throws SQLException;
    }

    private void execute(String operation, String sql, Binder binder) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            binder.bind(connection, statement);
            statement.executeUpdate();
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private <T> T queryOne(String operation, String sql, ParameterSetter parameters, RowMapper<T> mapper) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            parameters.set(statement);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next() ? mapper.map(rows) : null;
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private <T> List<T> queryList(String operation, String sql, ParameterSetter parameters, RowMapper<T> mapper) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            parameters.set(statement);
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

    private NotificationRecord mapNotification(ResultSet rows) throws SQLException {
        return new NotificationRecord(
                rows.getString("id"),
                rows.getString("user_id"),
                rows.getString("type"),
                rows.getString("title"),
                rows.getString("body"),
                rows.getString("action_url"),
                rows.getString("severity"),
                textArray(rows, "requested_channels"),
                textArray(rows, "delivery_channels"),
                readMetadata(rows.getString("metadata")),
                rows.getBoolean("muted"),
                rows.getBoolean("read"),
                instant(rows, "created_at"),
                instant(rows, "read_at"),
                instant(rows, "expires_at"));
    }

    private static DeviceRecord mapDevice(ResultSet rows) throws SQLException {
        return new DeviceRecord(
                rows.getString("id"),
                rows.getString("user_id"),
                rows.getString("platform"),
                rows.getString("push_token"),
                rows.getString("device_name"),
                rows.getString("locale"),
                rows.getString("app_version"),
                rows.getBoolean("enabled"),
                instant(rows, "created_at"),
                instant(rows, "updated_at"));
    }

    private String metadataJson(Map<String, String> metadata) {
        try {
            return objectMapper.writeValueAsString(metadata == null ? Map.of() : metadata);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("The notification store could not encode metadata.", exception);
        }
    }

    private Map<String, String> readMetadata(String json) {
        try {
            return json == null ? Map.of() : Collections.unmodifiableMap(objectMapper.readValue(json, METADATA_TYPE));
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("The notification store could not decode metadata.", exception);
        }
    }

    private static void setTextArray(Connection connection, PreparedStatement statement, int index,
            List<String> values) throws SQLException {
        List<String> items = values == null ? List.of() : values;
        statement.setArray(index, connection.createArrayOf("text", items.toArray(new String[0])));
    }

    private static List<String> textArray(ResultSet rows, String column) throws SQLException {
        Array array = rows.getArray(column);
        if (array == null) {
            return List.of();
        }
        List<String> values = List.copyOf(Arrays.asList((String[]) array.getArray()));
        array.free();
        return values;
    }

    private static Timestamp timestamp(Instant value) {
        return value == null ? null : Timestamp.from(value);
    }

    private static Instant instant(ResultSet rows, String column) throws SQLException {
        Timestamp value = rows.getTimestamp(column);
        return value == null ? null : value.toInstant();
    }

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content: devices carry push tokens, notifications carry messages.
        return new IllegalStateException("The notification store could not " + operation + ".", exception);
    }
}
