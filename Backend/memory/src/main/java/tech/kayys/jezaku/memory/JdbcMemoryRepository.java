package tech.kayys.jezaku.memory;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Instance;
import jakarta.enterprise.inject.Typed;
import jakarta.inject.Inject;
import tech.kayys.jezaku.geo.GeoBounds;
import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchor;

import javax.sql.DataSource;
import java.sql.Array;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.sql.Types;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/**
 * PostgreSQL store for memories. Selected instead of the in-memory store when the datasource is
 * active (see {@link MemoryRepositoryProducer}). Every statement is parameterized and runs in its
 * own auto-committed unit: each repository call changes one table row, so no multi-statement
 * transaction is needed. Errors never carry SQL text, coordinates or other row content.
 */
@ApplicationScoped
@Typed(JdbcMemoryRepository.class)
public class JdbcMemoryRepository implements MemoryRepository {
    private static final String MEMORY_COLUMNS = """
            id, owner_id, media_id, media_status, moderation_status, media_url, thumbnail_url, caption,
            latitude, longitude, altitude_meters, heading_degrees, compass_degrees, pitch_degrees,
            roll_degrees, gps_accuracy_meters, anchor_type, visibility, tags, place_id, captured_at,
            created_at, frame_style, media_content_type, media_duration_millis,
            altitude_accuracy_meters, heading_spread_degrees""";

    @Inject
    Instance<DataSource> dataSource;

    @Inject
    ObjectMapper objectMapper;

    @Override
    public void save(MemoryRecord memory) {
        String upsert = "INSERT INTO memory (" + MEMORY_COLUMNS + ") VALUES ("
                + "?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (id) DO UPDATE SET "
                + "owner_id = EXCLUDED.owner_id, media_id = EXCLUDED.media_id, "
                + "media_status = EXCLUDED.media_status, moderation_status = EXCLUDED.moderation_status, "
                + "media_url = EXCLUDED.media_url, thumbnail_url = EXCLUDED.thumbnail_url, "
                + "caption = EXCLUDED.caption, latitude = EXCLUDED.latitude, longitude = EXCLUDED.longitude, "
                + "altitude_meters = EXCLUDED.altitude_meters, heading_degrees = EXCLUDED.heading_degrees, "
                + "compass_degrees = EXCLUDED.compass_degrees, pitch_degrees = EXCLUDED.pitch_degrees, "
                + "roll_degrees = EXCLUDED.roll_degrees, gps_accuracy_meters = EXCLUDED.gps_accuracy_meters, "
                + "anchor_type = EXCLUDED.anchor_type, visibility = EXCLUDED.visibility, tags = EXCLUDED.tags, "
                + "place_id = EXCLUDED.place_id, captured_at = EXCLUDED.captured_at, "
                + "created_at = EXCLUDED.created_at, frame_style = EXCLUDED.frame_style, "
                + "media_content_type = EXCLUDED.media_content_type, "
                + "media_duration_millis = EXCLUDED.media_duration_millis, "
                + "altitude_accuracy_meters = EXCLUDED.altitude_accuracy_meters, "
                + "heading_spread_degrees = EXCLUDED.heading_spread_degrees";
        try (Connection connection = dataSource.get().getConnection();
             PreparedStatement statement = connection.prepareStatement(upsert)) {
            int i = 1;
            statement.setString(i++, memory.id());
            statement.setString(i++, memory.ownerId());
            statement.setString(i++, memory.mediaId());
            statement.setString(i++, memory.mediaStatus());
            statement.setString(i++, memory.moderationStatus());
            statement.setString(i++, memory.mediaUrl());
            statement.setString(i++, memory.thumbnailUrl());
            statement.setString(i++, memory.caption());
            statement.setDouble(i++, memory.position().latitude());
            statement.setDouble(i++, memory.position().longitude());
            setNullableDouble(statement, i++, memory.position().altitudeMeters());
            setNullableDouble(statement, i++, memory.headingDegrees());
            setNullableDouble(statement, i++, memory.compassDegrees());
            setNullableDouble(statement, i++, memory.pitchDegrees());
            setNullableDouble(statement, i++, memory.rollDegrees());
            setNullableDouble(statement, i++, memory.gpsAccuracyMeters());
            statement.setString(i++, memory.anchorType());
            statement.setString(i++, memory.visibility());
            List<String> tags = memory.tags() == null ? List.of() : memory.tags();
            Array tagArray = connection.createArrayOf("text", tags.toArray(new String[0]));
            statement.setArray(i++, tagArray);
            statement.setString(i++, memory.placeId());
            statement.setTimestamp(i++, timestamp(memory.capturedAt()));
            statement.setTimestamp(i++, timestamp(memory.createdAt()));
            statement.setString(i++, memory.frameStyle());
            statement.setString(i++, memory.mediaContentType());
            if (memory.mediaDurationMillis() == null) {
                statement.setNull(i++, Types.BIGINT);
            } else {
                statement.setLong(i++, memory.mediaDurationMillis());
            }
            setNullableDouble(statement, i++, memory.altitudeAccuracyMeters());
            setNullableDouble(statement, i, memory.headingSpreadDegrees());
            statement.executeUpdate();
            tagArray.free();
        } catch (SQLException exception) {
            throw failure("save a memory", exception);
        }
    }

    @Override
    public MemoryRecord findById(String id) {
        String sql = "SELECT " + MEMORY_COLUMNS + " FROM memory WHERE id = ?";
        try (Connection connection = dataSource.get().getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, id);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next() ? readMemory(rows) : null;
            }
        } catch (SQLException exception) {
            throw failure("read a memory", exception);
        }
    }

    @Override
    public List<MemoryRecord> findAll() {
        return query("list memories", "", statement -> { });
    }

    @Override
    public List<MemoryRecord> findWithin(GeoBounds bounds) {
        // Served by memory_position_idx; a box over the antimeridian is two longitude ranges.
        String longitudes = bounds.crossesAntimeridian()
                ? "(longitude >= ? OR longitude <= ?)"
                : "longitude BETWEEN ? AND ?";
        return query(
                "list nearby memories",
                "WHERE latitude BETWEEN ? AND ? AND " + longitudes,
                statement -> {
                    statement.setDouble(1, bounds.minLatitude());
                    statement.setDouble(2, bounds.maxLatitude());
                    statement.setDouble(3, bounds.minLongitude());
                    statement.setDouble(4, bounds.maxLongitude());
                });
    }

    @Override
    public List<MemoryRecord> findFeedBatch(Instant afterCapturedAt, String afterId, int limit) {
        // Served by memory_feed_order_idx. The id is compared bytewise ("C" collation) because the feed order is
        // defined by String.compareTo in MemoryFeedCursor; a locale collation could order ids differently and
        // make a cursor skip or repeat rows. A memory without a capture time has no place in the order.
        boolean first = afterCapturedAt == null || afterId == null;
        String sql = "SELECT " + MEMORY_COLUMNS + " FROM memory "
                + "WHERE captured_at IS NOT NULL "
                + (first ? "" : "AND (captured_at < ? OR (captured_at = ? AND id COLLATE \"C\" < ?)) ")
                + "ORDER BY captured_at DESC, id COLLATE \"C\" DESC LIMIT ?";
        try (Connection connection = dataSource.get().getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            int i = 1;
            if (!first) {
                Timestamp at = Timestamp.from(afterCapturedAt);
                statement.setTimestamp(i++, at);
                statement.setTimestamp(i++, at);
                statement.setString(i++, afterId);
            }
            statement.setInt(i, limit);
            try (ResultSet rows = statement.executeQuery()) {
                List<MemoryRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(readMemory(rows));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure("page the feed", exception);
        }
    }

    @Override
    public List<MemoryRecord> findByOwner(String ownerId) {
        return query("list a user's memories", "WHERE owner_id = ?", statement -> statement.setString(1, ownerId));
    }

    @Override
    public List<MemoryRecord> findByMediaId(String mediaId) {
        return query("list memories of a media item", "WHERE media_id = ?",
                statement -> statement.setString(1, mediaId));
    }

    @FunctionalInterface
    private interface ParameterBinder {
        void bind(PreparedStatement statement) throws SQLException;
    }

    private List<MemoryRecord> query(String operation, String where, ParameterBinder binder) {
        String sql = "SELECT " + MEMORY_COLUMNS + " FROM memory " + where + " ORDER BY created_at, id";
        try (Connection connection = dataSource.get().getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            binder.bind(statement);
            try (ResultSet rows = statement.executeQuery()) {
                List<MemoryRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(readMemory(rows));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    @Override
    public boolean saveAnchorHistory(MemoryAnchorHistoryRecord event) {
        String sql = "INSERT INTO memory_anchor_history "
                + "(event_id, memory_id, revision, actor_user_id, source, anchor, recorded_at) "
                + "VALUES (?, ?, ?, ?, ?, CAST(? AS jsonb), ?) "
                // Either unique key (event id, or memory id plus revision) being taken means nothing is stored.
                + "ON CONFLICT DO NOTHING";
        try (Connection connection = dataSource.get().getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, event.eventId());
            statement.setString(2, event.memoryId());
            statement.setInt(3, event.revision());
            statement.setString(4, event.actorUserId());
            statement.setString(5, event.source());
            statement.setString(6, objectMapper.writeValueAsString(event.anchor()));
            statement.setTimestamp(7, timestamp(event.recordedAt()));
            return statement.executeUpdate() > 0;
        } catch (SQLException exception) {
            throw failure("save anchor history", exception);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("The memory store could not encode an anchor event.", exception);
        }
    }

    @Override
    public List<MemoryAnchorHistoryRecord> anchorHistory(String memoryId) {
        String sql = "SELECT event_id, memory_id, revision, actor_user_id, source, anchor::text AS anchor, "
                + "recorded_at FROM memory_anchor_history WHERE memory_id = ? ORDER BY revision, recorded_at, event_id";
        try (Connection connection = dataSource.get().getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, memoryId);
            try (ResultSet rows = statement.executeQuery()) {
                List<MemoryAnchorHistoryRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new MemoryAnchorHistoryRecord(
                            rows.getString("event_id"),
                            rows.getString("memory_id"),
                            rows.getInt("revision"),
                            rows.getString("actor_user_id"),
                            rows.getString("source"),
                            objectMapper.readValue(rows.getString("anchor"), MemoryAnchor.class),
                            instant(rows, "recorded_at")));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure("read anchor history", exception);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("The memory store could not decode an anchor event.", exception);
        }
    }

    @Override
    public MemoryMediaSnapshotProgressRecord saveMediaSnapshotProgress(MemoryMediaSnapshotProgressRecord progress) {
        String sql = "INSERT INTO memory_media_snapshot_progress (media_id, last_sequence, updated_at) "
                + "VALUES (?, ?, ?) ON CONFLICT (media_id) DO UPDATE SET "
                + "last_sequence = EXCLUDED.last_sequence, updated_at = EXCLUDED.updated_at";
        try (Connection connection = dataSource.get().getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, progress.mediaId());
            statement.setLong(2, progress.lastSequence());
            statement.setTimestamp(3, timestamp(progress.updatedAt()));
            statement.executeUpdate();
            return progress;
        } catch (SQLException exception) {
            throw failure("save media snapshot progress", exception);
        }
    }

    @Override
    public MemoryMediaSnapshotProgressRecord findMediaSnapshotProgress(String mediaId) {
        String sql = "SELECT media_id, last_sequence, updated_at FROM memory_media_snapshot_progress "
                + "WHERE media_id = ?";
        try (Connection connection = dataSource.get().getConnection();
             PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, mediaId);
            try (ResultSet rows = statement.executeQuery()) {
                if (!rows.next()) {
                    return null;
                }
                return new MemoryMediaSnapshotProgressRecord(
                        rows.getString("media_id"), rows.getLong("last_sequence"), instant(rows, "updated_at"));
            }
        } catch (SQLException exception) {
            throw failure("read media snapshot progress", exception);
        }
    }

    @Override
    public boolean deleteById(String id) {
        // The anchor history goes with the memory (ON DELETE CASCADE).
        try (Connection connection = dataSource.get().getConnection();
             PreparedStatement statement = connection.prepareStatement("DELETE FROM memory WHERE id = ?")) {
            statement.setString(1, id);
            return statement.executeUpdate() > 0;
        } catch (SQLException exception) {
            throw failure("delete a memory", exception);
        }
    }

    private MemoryRecord readMemory(ResultSet rows) throws SQLException {
        Array tagArray = rows.getArray("tags");
        List<String> tags = tagArray == null
                ? List.of()
                : List.copyOf(Arrays.asList((String[]) tagArray.getArray()));
        if (tagArray != null) {
            tagArray.free();
        }
        return new MemoryRecord(
                rows.getString("id"),
                rows.getString("owner_id"),
                rows.getString("media_id"),
                rows.getString("media_status"),
                rows.getString("moderation_status"),
                rows.getString("media_url"),
                rows.getString("thumbnail_url"),
                rows.getString("caption"),
                new GeoPoint(
                        rows.getDouble("latitude"),
                        rows.getDouble("longitude"),
                        nullableDouble(rows, "altitude_meters")),
                nullableDouble(rows, "heading_degrees"),
                nullableDouble(rows, "compass_degrees"),
                nullableDouble(rows, "pitch_degrees"),
                nullableDouble(rows, "roll_degrees"),
                nullableDouble(rows, "gps_accuracy_meters"),
                rows.getString("anchor_type"),
                rows.getString("visibility"),
                tags,
                rows.getString("place_id"),
                instant(rows, "captured_at"),
                instant(rows, "created_at"),
                rows.getString("frame_style"),
                rows.getString("media_content_type"),
                nullableLong(rows, "media_duration_millis"),
                nullableDouble(rows, "altitude_accuracy_meters"),
                nullableDouble(rows, "heading_spread_degrees"));
    }

    private static void setNullableDouble(PreparedStatement statement, int index, Double value)
            throws SQLException {
        if (value == null) {
            statement.setNull(index, Types.DOUBLE);
        } else {
            statement.setDouble(index, value);
        }
    }

    private static Double nullableDouble(ResultSet rows, String column) throws SQLException {
        double value = rows.getDouble(column);
        return rows.wasNull() ? null : value;
    }

    private static Long nullableLong(ResultSet rows, String column) throws SQLException {
        long value = rows.getLong(column);
        return rows.wasNull() ? null : value;
    }

    private static Timestamp timestamp(Instant instant) {
        return instant == null ? null : Timestamp.from(instant);
    }

    private static Instant instant(ResultSet rows, String column) throws SQLException {
        Timestamp value = rows.getTimestamp(column);
        return value == null ? null : value.toInstant();
    }

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content: memories carry precise locations.
        return new IllegalStateException("The memory store could not " + operation + ".", exception);
    }
}
