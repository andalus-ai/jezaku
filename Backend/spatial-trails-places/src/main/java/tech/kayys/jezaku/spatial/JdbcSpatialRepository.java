package tech.kayys.jezaku.spatial;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Instance;
import jakarta.enterprise.inject.Typed;
import jakarta.inject.Inject;
import tech.kayys.jezaku.spatial.SpatialDtos.GeoPoint;

import javax.sql.DataSource;
import java.sql.Array;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.sql.Types;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * PostgreSQL store for anchors and trails. Selected instead of the in-memory store when the datasource is active (see
 * {@link SpatialRepositoryProducer}); the schema is created by this module's Flyway migration. Every statement is
 * parameterized and runs in its own auto-committed unit. Errors never carry SQL text or row content: trail history and
 * private anchors are personal data.
 */
@ApplicationScoped
@Typed(JdbcSpatialRepository.class)
public class JdbcSpatialRepository implements SpatialRepository {
    private static final String ANCHOR_COLUMNS =
            "anchor_id, owner_id, title, media_url, latitude, longitude, altitude_meters, heading_degrees, "
                    + "visibility, place_id, created_at";
    private static final String TRAIL_COLUMNS =
            "trail_id, user_id, title, source, memory_ids, started_at, finished_at, source_wall_id";
    private static final String NEWEST_FIRST = " ORDER BY finished_at DESC, trail_id";
    // Public to everyone; everything else only to the owner. A null viewer never matches an owner.
    private static final String VISIBLE = "(visibility = 'public' OR owner_id = ?)";

    @Inject
    Instance<DataSource> dataSource;

    // ---- anchors

    @Override
    public void saveAnchor(AnchorRecord anchor) {
        GeoPoint position = anchor.position();
        update("INSERT INTO spatial_anchor (" + ANCHOR_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (anchor_id) DO NOTHING", "save an anchor",
                anchor.id(), anchor.ownerId(), anchor.title(), anchor.mediaUrl(), position.latitude(),
                position.longitude(), nullable(position.altitudeMeters(), Types.DOUBLE),
                nullable(anchor.headingDegrees(), Types.DOUBLE), anchor.visibility(),
                nullable(anchor.placeId(), Types.VARCHAR), ts(anchor.createdAt()));
    }

    @Override
    public List<AnchorRecord> findVisibleAnchorsInBox(
            String viewerId, double minLatitude, double maxLatitude, double minLongitude, double maxLongitude) {
        return query("SELECT " + ANCHOR_COLUMNS + " FROM spatial_anchor WHERE latitude BETWEEN ? AND ? "
                + "AND longitude BETWEEN ? AND ? AND " + VISIBLE + " ORDER BY anchor_id", "list anchors",
                JdbcSpatialRepository::anchor, minLatitude, maxLatitude, minLongitude, maxLongitude,
                viewerId == null ? "" : viewerId);
    }

    @Override
    public List<AnchorRecord> findVisibleAnchorsByPlaces(String viewerId, Collection<String> placeIds) {
        if (placeIds.isEmpty()) {
            return List.of();
        }
        return query("SELECT " + ANCHOR_COLUMNS + " FROM spatial_anchor WHERE place_id = ANY (?) AND " + VISIBLE
                + " ORDER BY anchor_id", "list anchors", JdbcSpatialRepository::anchor,
                textArray(placeIds), viewerId == null ? "" : viewerId);
    }

    // ---- trails

    @Override
    public void saveTrail(TrailRecord trail) {
        update("INSERT INTO spatial_trail (trail_id, user_id, title, source, memory_ids, started_at, finished_at, "
                + "elapsed_seconds, source_wall_id) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT (trail_id) DO NOTHING",
                "save a trail", trail.id(), trail.userId(), trail.title(), trail.source(),
                textArray(trail.memoryIds()), ts(trail.startedAt()), ts(trail.finishedAt()), trail.elapsedSeconds(),
                nullable(trail.sourceWallId(), Types.VARCHAR));
    }

    @Override
    public TrailRecord findTrail(String trailId) {
        return first(query("SELECT " + TRAIL_COLUMNS + " FROM spatial_trail WHERE trail_id = ?", "read a trail",
                JdbcSpatialRepository::trail, trailId));
    }

    @Override
    public List<TrailRecord> findTrailsByUser(String userId, int limit) {
        return query("SELECT " + TRAIL_COLUMNS + " FROM spatial_trail WHERE user_id = ?" + NEWEST_FIRST + " LIMIT ?",
                "list trails", JdbcSpatialRepository::trail, userId, Math.max(limit, 0));
    }

    @Override
    public TrailStats trailStats(String userId) {
        long[] totals = first(query("SELECT count(*), coalesce(sum(cardinality(memory_ids)), 0), "
                + "coalesce(sum(elapsed_seconds), 0) FROM spatial_trail WHERE user_id = ?", "summarize trails",
                rows -> new long[] {rows.getLong(1), rows.getLong(2), rows.getLong(3)}, userId));
        // Ties: the fastest trail is the most recently finished among equals, then the lower id.
        String fastest = first(query("SELECT trail_id FROM spatial_trail WHERE user_id = ? "
                + "ORDER BY elapsed_seconds, finished_at DESC, trail_id LIMIT 1", "summarize trails",
                rows -> rows.getString(1), userId));
        String latest = first(query("SELECT trail_id FROM spatial_trail WHERE user_id = ?" + NEWEST_FIRST + " LIMIT 1",
                "summarize trails", rows -> rows.getString(1), userId));
        Map<String, Integer> sources = new LinkedHashMap<>();
        for (Map.Entry<String, Integer> entry : query("SELECT source, count(*) FROM spatial_trail WHERE user_id = ? "
                + "GROUP BY source ORDER BY source", "summarize trails",
                rows -> Map.entry(rows.getString(1), rows.getInt(2)), userId)) {
            sources.put(entry.getKey(), entry.getValue());
        }
        return new TrailStats((int) totals[0], (int) totals[1], totals[2], fastest, latest, sources);
    }

    @Override
    public int deleteTrailsByUser(String userId) {
        // Saved marks go with their trails (on delete cascade).
        return executeUpdate("DELETE FROM spatial_trail WHERE user_id = ?", "delete trails", userId);
    }

    @Override
    public void saveTrailMark(String userId, String trailId) {
        update("INSERT INTO spatial_saved_trail (user_id, trail_id) VALUES (?, ?) ON CONFLICT DO NOTHING",
                "save a trail mark", userId, trailId);
    }

    @Override
    public void removeTrailMark(String userId, String trailId) {
        update("DELETE FROM spatial_saved_trail WHERE user_id = ? AND trail_id = ?", "remove a trail mark", userId,
                trailId);
    }

    @Override
    public Set<String> findSavedTrailIds(String userId) {
        return Set.copyOf(query("SELECT trail_id FROM spatial_saved_trail WHERE user_id = ?", "list saved trails",
                rows -> rows.getString(1), userId));
    }

    @Override
    public List<TrailRecord> findSavedTrails(String userId) {
        return query("SELECT " + TRAIL_COLUMNS + " FROM spatial_trail WHERE user_id = ? AND trail_id IN "
                + "(SELECT trail_id FROM spatial_saved_trail WHERE user_id = ?)" + NEWEST_FIRST,
                "list saved trails", JdbcSpatialRepository::trail, userId, userId);
    }

    @Override
    public List<TrailRecord> findUserTrailsTouching(String userId, Collection<String> stopIds, int limit) {
        if (stopIds.isEmpty()) {
            return List.of();
        }
        return query("SELECT " + TRAIL_COLUMNS + " FROM spatial_trail WHERE user_id = ? AND memory_ids && ?"
                + NEWEST_FIRST + " LIMIT ?", "list trails", JdbcSpatialRepository::trail, userId, textArray(stopIds),
                Math.max(limit, 0));
    }

    @Override
    public int countTrailsTouching(Collection<String> stopIds) {
        if (stopIds.isEmpty()) {
            return 0;
        }
        return first(query("SELECT count(*) FROM spatial_trail WHERE memory_ids && ?", "count trails",
                rows -> rows.getInt(1), textArray(stopIds)));
    }

    // ---- row mapping

    private static AnchorRecord anchor(ResultSet rows) throws SQLException {
        double altitude = rows.getDouble("altitude_meters");
        Double altitudeMeters = rows.wasNull() ? null : altitude;
        double heading = rows.getDouble("heading_degrees");
        Double headingDegrees = rows.wasNull() ? null : heading;
        return new AnchorRecord(
                rows.getString("anchor_id"),
                rows.getString("owner_id"),
                rows.getString("title"),
                rows.getString("media_url"),
                new GeoPoint(rows.getDouble("latitude"), rows.getDouble("longitude"), altitudeMeters),
                headingDegrees,
                rows.getString("visibility"),
                rows.getString("place_id"),
                rows.getTimestamp("created_at").toInstant());
    }

    private static TrailRecord trail(ResultSet rows) throws SQLException {
        Array stops = rows.getArray("memory_ids");
        return new TrailRecord(
                rows.getString("trail_id"),
                rows.getString("user_id"),
                rows.getString("title"),
                rows.getString("source"),
                List.of((String[]) stops.getArray()),
                rows.getTimestamp("started_at").toInstant(),
                rows.getTimestamp("finished_at").toInstant(),
                rows.getString("source_wall_id"));
    }

    // ---- plumbing

    /** A typed SQL NULL parameter, or the value itself. */
    private record Null(int sqlType) { }

    private static Object nullable(Object value, int sqlType) {
        return value == null ? new Null(sqlType) : value;
    }

    /** A text[] parameter, created on the statement's connection when bound. */
    private record TextArray(Collection<String> values) { }

    private static TextArray textArray(Collection<String> values) {
        return new TextArray(values);
    }

    @FunctionalInterface
    private interface RowMapper<T> {
        T map(ResultSet rows) throws SQLException;
    }

    private static Timestamp ts(java.time.Instant instant) {
        return Timestamp.from(instant);
    }

    private static <T> T first(List<T> rows) {
        return rows.isEmpty() ? null : rows.get(0);
    }

    private static void bind(Connection connection, PreparedStatement statement, Object[] parameters)
            throws SQLException {
        for (int i = 0; i < parameters.length; i++) {
            Object parameter = parameters[i];
            if (parameter instanceof Null missing) {
                statement.setNull(i + 1, missing.sqlType());
            } else if (parameter instanceof TextArray array) {
                statement.setArray(i + 1, connection.createArrayOf("text", array.values().toArray(new String[0])));
            } else {
                statement.setObject(i + 1, parameter);
            }
        }
    }

    private <T> List<T> query(String sql, String operation, RowMapper<T> mapper, Object... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(connection, statement, parameters);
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

    private void update(String sql, String operation, Object... parameters) {
        executeUpdate(sql, operation, parameters);
    }

    private int executeUpdate(String sql, String operation, Object... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(connection, statement, parameters);
            return statement.executeUpdate();
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content; the SQLSTATE tells the failure class apart in the logs.
        return new IllegalStateException(
                "The spatial store could not " + operation + " (SQLSTATE " + exception.getSQLState() + ").");
    }
}
