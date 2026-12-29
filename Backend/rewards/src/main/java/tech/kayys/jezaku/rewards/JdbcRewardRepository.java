package tech.kayys.jezaku.rewards;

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
import java.util.ArrayList;
import java.util.List;

/**
 * PostgreSQL store for the XP ledger and badges. Selected instead of the in-memory store when the datasource is
 * active (see {@link RewardRepositoryProducer}). Every statement is parameterized and runs in its own auto-committed
 * unit. "Save if absent" relies on the unique keys, so two concurrent requests for the same source event cannot both
 * award XP. Errors never carry SQL text or row content.
 */
@ApplicationScoped
@Typed(JdbcRewardRepository.class)
public class JdbcRewardRepository implements RewardRepository {
    private static final String EVENT_COLUMNS =
            "event_id, user_id, action, source_type, source_id, xp_awarded, occurred_at, created_at";
    private static final String BADGE_COLUMNS = "user_id, badge_id, title, description, category, earned_at";

    @Inject
    Instance<DataSource> dataSource;

    @Override
    public boolean saveEventIfAbsent(RewardEventRecord event) {
        String sql = "INSERT INTO reward_event (" + EVENT_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (user_id, action, source_type, source_id) DO NOTHING";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, event.eventId());
            statement.setString(2, event.userId());
            statement.setString(3, event.action());
            statement.setString(4, event.sourceType());
            statement.setString(5, event.sourceId());
            statement.setInt(6, event.xpAwarded());
            statement.setTimestamp(7, Timestamp.from(event.occurredAt()));
            statement.setTimestamp(8, Timestamp.from(event.createdAt()));
            return statement.executeUpdate() == 1;
        } catch (SQLException exception) {
            throw failure("save a reward event", exception);
        }
    }

    @Override
    public RewardEventRecord findEvent(String userId, String action, String sourceType, String sourceId) {
        List<RewardEventRecord> found = queryEvents("SELECT " + EVENT_COLUMNS + " FROM reward_event WHERE user_id = ? "
                + "AND action = ? AND source_type = ? AND source_id = ?", "read a reward event",
                userId, action, sourceType, sourceId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public List<RewardEventRecord> findEventsByUser(String userId) {
        return queryEvents("SELECT " + EVENT_COLUMNS + " FROM reward_event WHERE user_id = ? "
                + "ORDER BY occurred_at, event_id COLLATE \"C\"", "list a user's reward events", userId);
    }

    @Override
    public boolean saveBadgeIfAbsent(BadgeRecord badge) {
        String sql = "INSERT INTO reward_badge (" + BADGE_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (user_id, badge_id) DO NOTHING";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, badge.userId());
            statement.setString(2, badge.badgeId());
            statement.setString(3, badge.title());
            statement.setString(4, badge.description());
            statement.setString(5, badge.category());
            statement.setTimestamp(6, Timestamp.from(badge.earnedAt()));
            return statement.executeUpdate() == 1;
        } catch (SQLException exception) {
            throw failure("save a badge", exception);
        }
    }

    @Override
    public List<BadgeRecord> findBadgesByUser(String userId) {
        String sql = "SELECT " + BADGE_COLUMNS + " FROM reward_badge WHERE user_id = ? "
                + "ORDER BY earned_at DESC, badge_id COLLATE \"C\"";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, userId);
            try (ResultSet rows = statement.executeQuery()) {
                List<BadgeRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new BadgeRecord(
                            rows.getString("user_id"),
                            rows.getString("badge_id"),
                            rows.getString("title"),
                            rows.getString("description"),
                            rows.getString("category"),
                            rows.getTimestamp("earned_at").toInstant()));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure("list a user's badges", exception);
        }
    }

    @Override
    public List<RewardUserXp> topUsersByXp(Instant since, int limit) {
        String sql = "SELECT user_id, SUM(xp_awarded) AS xp FROM reward_event"
                + (since == null ? "" : " WHERE occurred_at >= ?")
                + " GROUP BY user_id HAVING SUM(xp_awarded) > 0"
                + " ORDER BY xp DESC, user_id COLLATE \"C\" LIMIT ?";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            int i = 1;
            if (since != null) {
                statement.setTimestamp(i++, Timestamp.from(since));
            }
            statement.setInt(i, limit);
            try (ResultSet rows = statement.executeQuery()) {
                List<RewardUserXp> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new RewardUserXp(rows.getString("user_id"), rows.getInt("xp")));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure("rank users", exception);
        }
    }

    private List<RewardEventRecord> queryEvents(String sql, String operation, String... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            for (int i = 0; i < parameters.length; i++) {
                statement.setString(i + 1, parameters[i]);
            }
            try (ResultSet rows = statement.executeQuery()) {
                List<RewardEventRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new RewardEventRecord(
                            rows.getString("event_id"),
                            rows.getString("user_id"),
                            rows.getString("action"),
                            rows.getString("source_type"),
                            rows.getString("source_id"),
                            rows.getInt("xp_awarded"),
                            rows.getTimestamp("occurred_at").toInstant(),
                            rows.getTimestamp("created_at").toInstant()));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content.
        return new IllegalStateException("The reward store could not " + operation + ".", exception);
    }
}
