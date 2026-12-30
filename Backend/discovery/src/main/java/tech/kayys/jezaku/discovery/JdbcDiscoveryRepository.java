package tech.kayys.jezaku.discovery;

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
import java.time.Instant;
import java.util.HashMap;
import java.util.Map;

/**
 * PostgreSQL store for discovery feedback. Selected instead of the in-memory store when the datasource is active (see
 * {@link DiscoveryRepositoryProducer}). Every statement is parameterized and runs in its own auto-committed unit.
 * Errors never carry SQL text or row content: feedback shows what a user hid or saved.
 */
@ApplicationScoped
@Typed(JdbcDiscoveryRepository.class)
public class JdbcDiscoveryRepository implements DiscoveryRepository {
    @Inject
    Instance<DataSource> dataSource;

    @Override
    public FeedbackRecord upsertFeedback(String userId, String targetType, String targetId, String action,
            Instant now) {
        String sql = "INSERT INTO discovery_feedback (user_id, target_type, target_id, action, created_at, "
                + "updated_at) VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT (user_id, target_type, target_id) DO UPDATE "
                + "SET action = EXCLUDED.action, updated_at = EXCLUDED.updated_at RETURNING created_at";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, userId);
            statement.setString(2, targetType);
            statement.setString(3, targetId);
            statement.setString(4, action);
            statement.setTimestamp(5, Timestamp.from(now));
            statement.setTimestamp(6, Timestamp.from(now));
            try (ResultSet rows = statement.executeQuery()) {
                rows.next();
                return new FeedbackRecord(userId, targetType, targetId, action,
                        rows.getTimestamp("created_at").toInstant(), now);
            }
        } catch (SQLException exception) {
            throw failure("save feedback", exception);
        }
    }

    @Override
    public FeedbackRecord findFeedback(String userId, String targetType, String targetId) {
        String sql = "SELECT action, created_at, updated_at FROM discovery_feedback "
                + "WHERE user_id = ? AND target_type = ? AND target_id = ?";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, userId);
            statement.setString(2, targetType);
            statement.setString(3, targetId);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next()
                        ? new FeedbackRecord(userId, targetType, targetId, rows.getString("action"),
                                rows.getTimestamp("created_at").toInstant(),
                                rows.getTimestamp("updated_at").toInstant())
                        : null;
            }
        } catch (SQLException exception) {
            throw failure("read feedback", exception);
        }
    }

    @Override
    public Map<String, String> findActionsByUser(String userId) {
        String sql = "SELECT target_type, target_id, action FROM discovery_feedback WHERE user_id = ?";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, userId);
            try (ResultSet rows = statement.executeQuery()) {
                Map<String, String> actions = new HashMap<>();
                while (rows.next()) {
                    actions.put(DiscoveryRepository.actionKey(rows.getString("target_type"),
                            rows.getString("target_id")), rows.getString("action"));
                }
                return actions;
            }
        } catch (SQLException exception) {
            throw failure("list a user's feedback", exception);
        }
    }

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content.
        return new IllegalStateException("The discovery store could not " + operation + ".", exception);
    }
}
