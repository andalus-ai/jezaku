package tech.kayys.jezaku.journeys;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Instance;
import jakarta.enterprise.inject.Typed;
import jakarta.inject.Inject;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.sql.Types;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * PostgreSQL store for journey progress. Selected instead of the in-memory store when the datasource is active (see
 * {@link JourneyRepositoryProducer}). Every statement is parameterized and runs in its own auto-committed unit; the
 * operations that must not race (a checkpoint completion, leaving the active state, a badge) are single statements
 * guarded by a key or a status condition. Errors never carry SQL text or row content.
 */
@ApplicationScoped
@Typed(JdbcJourneyRepository.class)
public class JdbcJourneyRepository implements JourneyRepository {
    private static final String SESSION_COLUMNS =
            "session_id, journey_id, user_id, status, started_at, updated_at, completed_at";
    private static final String BADGE_COLUMNS = "user_id, badge_id, title, journey_id, awarded_at";

    @Inject
    Instance<DataSource> dataSource;

    @Override
    public void saveSession(SessionRecord session) {
        String sql = "INSERT INTO journey_session (" + SESSION_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?)";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, session.sessionId());
            statement.setString(2, session.journeyId());
            statement.setString(3, session.userId());
            statement.setString(4, session.status());
            statement.setTimestamp(5, Timestamp.from(session.startedAt()));
            statement.setTimestamp(6, Timestamp.from(session.updatedAt()));
            if (session.completedAt() == null) {
                statement.setNull(7, Types.TIMESTAMP_WITH_TIMEZONE);
            } else {
                statement.setTimestamp(7, Timestamp.from(session.completedAt()));
            }
            statement.executeUpdate();
        } catch (SQLException exception) {
            throw failure("save a session", exception);
        }
        // A new session has no completed checkpoints; any given ones are stored one by one.
        session.completedCheckpoints().forEach((checkpointId, at) ->
                saveCheckpointCompletion(session.sessionId(), checkpointId, at));
    }

    @Override
    public SessionRecord findSession(String sessionId) {
        List<SessionRecord> found = querySessions(
                "SELECT " + SESSION_COLUMNS + " FROM journey_session WHERE session_id = ?",
                "read a session", sessionId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public List<SessionRecord> findSessionsByUser(String userId) {
        return querySessions("SELECT " + SESSION_COLUMNS + " FROM journey_session WHERE user_id = ? "
                + "ORDER BY started_at DESC, session_id COLLATE \"C\"", "list a user's sessions", userId);
    }

    @Override
    public boolean saveCheckpointCompletion(String sessionId, String checkpointId, Instant completedAt) {
        String sql = "INSERT INTO journey_session_checkpoint (session_id, checkpoint_id, completed_at) "
                + "VALUES (?, ?, ?) ON CONFLICT (session_id, checkpoint_id) DO NOTHING";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, sessionId);
            statement.setString(2, checkpointId);
            statement.setTimestamp(3, Timestamp.from(completedAt));
            return statement.executeUpdate() == 1;
        } catch (SQLException exception) {
            throw failure("save a completed checkpoint", exception);
        }
    }

    @Override
    public boolean updateActiveSession(String sessionId, String status, Instant updatedAt, Instant completedAt) {
        String sql = "UPDATE journey_session SET status = ?, updated_at = ?, "
                + "completed_at = COALESCE(?, completed_at) WHERE session_id = ? AND status = 'active'";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, status);
            statement.setTimestamp(2, Timestamp.from(updatedAt));
            if (completedAt == null) {
                statement.setNull(3, Types.TIMESTAMP_WITH_TIMEZONE);
            } else {
                statement.setTimestamp(3, Timestamp.from(completedAt));
            }
            statement.setString(4, sessionId);
            return statement.executeUpdate() == 1;
        } catch (SQLException exception) {
            throw failure("update a session", exception);
        }
    }

    @Override
    public boolean saveBadgeIfAbsent(BadgeRecord badge) {
        String sql = "INSERT INTO journey_badge (" + BADGE_COLUMNS + ") VALUES (?, ?, ?, ?, ?) "
                + "ON CONFLICT (user_id, badge_id) DO NOTHING";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, badge.userId());
            statement.setString(2, badge.badgeId());
            statement.setString(3, badge.title());
            statement.setString(4, badge.journeyId());
            statement.setTimestamp(5, Timestamp.from(badge.awardedAt()));
            return statement.executeUpdate() == 1;
        } catch (SQLException exception) {
            throw failure("save a badge", exception);
        }
    }

    @Override
    public BadgeRecord findBadge(String userId, String badgeId) {
        List<BadgeRecord> found = queryBadges("SELECT " + BADGE_COLUMNS
                + " FROM journey_badge WHERE user_id = ? AND badge_id = ?", "read a badge", userId, badgeId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public List<BadgeRecord> findBadgesByUser(String userId) {
        return queryBadges("SELECT " + BADGE_COLUMNS + " FROM journey_badge WHERE user_id = ? "
                + "ORDER BY awarded_at DESC, badge_id COLLATE \"C\"", "list a user's badges", userId);
    }

    private List<SessionRecord> querySessions(String sql, String operation, String parameter) {
        try (Connection connection = dataSource.get().getConnection()) {
            List<SessionRecord> sessions = new ArrayList<>();
            try (PreparedStatement statement = connection.prepareStatement(sql)) {
                statement.setString(1, parameter);
                try (ResultSet rows = statement.executeQuery()) {
                    while (rows.next()) {
                        Timestamp completedAt = rows.getTimestamp("completed_at");
                        sessions.add(new SessionRecord(
                                rows.getString("session_id"),
                                rows.getString("journey_id"),
                                rows.getString("user_id"),
                                rows.getString("status"),
                                Map.of(),
                                rows.getTimestamp("started_at").toInstant(),
                                rows.getTimestamp("updated_at").toInstant(),
                                completedAt == null ? null : completedAt.toInstant()));
                    }
                }
            }
            List<SessionRecord> result = new ArrayList<>();
            for (SessionRecord session : sessions) {
                result.add(new SessionRecord(session.sessionId(), session.journeyId(), session.userId(),
                        session.status(), completedCheckpoints(connection, session.sessionId()),
                        session.startedAt(), session.updatedAt(), session.completedAt()));
            }
            return List.copyOf(result);
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private static Map<String, Instant> completedCheckpoints(Connection connection, String sessionId)
            throws SQLException {
        String sql = "SELECT checkpoint_id, completed_at FROM journey_session_checkpoint WHERE session_id = ? "
                + "ORDER BY completed_at, checkpoint_id COLLATE \"C\"";
        try (PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, sessionId);
            try (ResultSet rows = statement.executeQuery()) {
                Map<String, Instant> completed = new LinkedHashMap<>();
                while (rows.next()) {
                    completed.put(rows.getString("checkpoint_id"), rows.getTimestamp("completed_at").toInstant());
                }
                return Map.copyOf(completed);
            }
        }
    }

    private List<BadgeRecord> queryBadges(String sql, String operation, String... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            for (int i = 0; i < parameters.length; i++) {
                statement.setString(i + 1, parameters[i]);
            }
            try (ResultSet rows = statement.executeQuery()) {
                List<BadgeRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new BadgeRecord(
                            rows.getString("user_id"),
                            rows.getString("badge_id"),
                            rows.getString("title"),
                            rows.getString("journey_id"),
                            rows.getTimestamp("awarded_at").toInstant()));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content.
        return new IllegalStateException("The journey store could not " + operation + ".", exception);
    }
}
