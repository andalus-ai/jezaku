package tech.kayys.jezaku.engagement;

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
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * PostgreSQL store for reactions, comments and bookmarks. Selected instead of the in-memory store when the datasource is
 * active (see {@link EngagementRepositoryProducer}). Every statement is parameterized and runs in its own
 * auto-committed unit. Errors never carry SQL text or row content: comments are user-written text.
 */
@ApplicationScoped
@Typed(JdbcEngagementRepository.class)
public class JdbcEngagementRepository implements EngagementRepository {
    private static final String COMMENT_COLUMNS =
            "comment_id, user_id, target_type, target_id, body, status, created_at, updated_at";

    @Inject
    Instance<DataSource> dataSource;

    @Override
    public ReactionRecord upsertReaction(String userId, String targetType, String targetId, String reaction,
            Instant now) {
        String sql = "INSERT INTO engagement_reaction (user_id, target_type, target_id, reaction, created_at, "
                + "updated_at) VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT (user_id, target_type, target_id) DO UPDATE "
                + "SET reaction = EXCLUDED.reaction, updated_at = EXCLUDED.updated_at RETURNING created_at";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, userId);
            statement.setString(2, targetType);
            statement.setString(3, targetId);
            statement.setString(4, reaction);
            statement.setTimestamp(5, Timestamp.from(now));
            statement.setTimestamp(6, Timestamp.from(now));
            try (ResultSet rows = statement.executeQuery()) {
                rows.next();
                return new ReactionRecord(userId, targetType, targetId, reaction,
                        rows.getTimestamp("created_at").toInstant(), now);
            }
        } catch (SQLException exception) {
            throw failure("save a reaction", exception);
        }
    }

    @Override
    public void deleteReaction(String userId, String targetType, String targetId) {
        update("DELETE FROM engagement_reaction WHERE user_id = ? AND target_type = ? AND target_id = ?",
                "remove a reaction", userId, targetType, targetId);
    }

    @Override
    public ReactionRecord findReaction(String userId, String targetType, String targetId) {
        String sql = "SELECT reaction, created_at, updated_at FROM engagement_reaction "
                + "WHERE user_id = ? AND target_type = ? AND target_id = ?";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, userId);
            statement.setString(2, targetType);
            statement.setString(3, targetId);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next()
                        ? new ReactionRecord(userId, targetType, targetId, rows.getString("reaction"),
                                rows.getTimestamp("created_at").toInstant(),
                                rows.getTimestamp("updated_at").toInstant())
                        : null;
            }
        } catch (SQLException exception) {
            throw failure("read a reaction", exception);
        }
    }

    @Override
    public Map<String, Integer> countReactions(String targetType, String targetId) {
        String sql = "SELECT reaction, count(*) AS total FROM engagement_reaction "
                + "WHERE target_type = ? AND target_id = ? GROUP BY reaction";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, targetType);
            statement.setString(2, targetId);
            try (ResultSet rows = statement.executeQuery()) {
                Map<String, Integer> counts = new LinkedHashMap<>();
                while (rows.next()) {
                    counts.put(rows.getString("reaction"), rows.getInt("total"));
                }
                return counts;
            }
        } catch (SQLException exception) {
            throw failure("count reactions", exception);
        }
    }

    @Override
    public void saveComment(CommentRecord comment) {
        String sql = "INSERT INTO engagement_comment (" + COMMENT_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (comment_id) DO UPDATE SET body = EXCLUDED.body, status = EXCLUDED.status, "
                + "updated_at = EXCLUDED.updated_at";
        update(sql, "save a comment", comment.commentId(), comment.userId(), comment.targetType(),
                comment.targetId(), comment.body(), comment.status(), Timestamp.from(comment.createdAt()),
                Timestamp.from(comment.updatedAt()));
    }

    @Override
    public CommentRecord findComment(String commentId) {
        List<CommentRecord> found = queryComments("SELECT " + COMMENT_COLUMNS
                + " FROM engagement_comment WHERE comment_id = ?", "read a comment", commentId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public boolean markCommentDeleted(String commentId, Instant updatedAt) {
        String sql = "UPDATE engagement_comment SET status = 'deleted', updated_at = ? "
                + "WHERE comment_id = ? AND status = 'active'";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setTimestamp(1, Timestamp.from(updatedAt));
            statement.setString(2, commentId);
            return statement.executeUpdate() == 1;
        } catch (SQLException exception) {
            throw failure("delete a comment", exception);
        }
    }

    @Override
    public List<CommentRecord> findActiveComments(String targetType, String targetId) {
        return queryComments("SELECT " + COMMENT_COLUMNS + " FROM engagement_comment WHERE target_type = ? "
                + "AND target_id = ? AND status = 'active' ORDER BY created_at, comment_id COLLATE \"C\"",
                "list comments", targetType, targetId);
    }

    @Override
    public int countActiveComments(String targetType, String targetId) {
        return count("SELECT count(*) FROM engagement_comment WHERE target_type = ? AND target_id = ? "
                + "AND status = 'active'", "count comments", targetType, targetId);
    }

    @Override
    public BookmarkRecord upsertBookmark(String userId, String targetType, String targetId, Instant now) {
        String sql = "INSERT INTO engagement_bookmark (user_id, target_type, target_id, created_at, updated_at) "
                + "VALUES (?, ?, ?, ?, ?) ON CONFLICT (user_id, target_type, target_id) DO UPDATE "
                + "SET updated_at = EXCLUDED.updated_at RETURNING created_at";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, userId);
            statement.setString(2, targetType);
            statement.setString(3, targetId);
            statement.setTimestamp(4, Timestamp.from(now));
            statement.setTimestamp(5, Timestamp.from(now));
            try (ResultSet rows = statement.executeQuery()) {
                rows.next();
                return new BookmarkRecord(userId, targetType, targetId,
                        rows.getTimestamp("created_at").toInstant(), now);
            }
        } catch (SQLException exception) {
            throw failure("save a bookmark", exception);
        }
    }

    @Override
    public void deleteBookmark(String userId, String targetType, String targetId) {
        update("DELETE FROM engagement_bookmark WHERE user_id = ? AND target_type = ? AND target_id = ?",
                "remove a bookmark", userId, targetType, targetId);
    }

    @Override
    public boolean isBookmarked(String userId, String targetType, String targetId) {
        return count("SELECT count(*) FROM engagement_bookmark WHERE user_id = ? AND target_type = ? "
                + "AND target_id = ?", "read a bookmark", userId, targetType, targetId) > 0;
    }

    @Override
    public int countBookmarks(String targetType, String targetId) {
        return count("SELECT count(*) FROM engagement_bookmark WHERE target_type = ? AND target_id = ?",
                "count bookmarks", targetType, targetId);
    }

    @Override
    public List<BookmarkRecord> findBookmarksByUser(String userId) {
        String sql = "SELECT user_id, target_type, target_id, created_at, updated_at FROM engagement_bookmark "
                + "WHERE user_id = ? ORDER BY created_at DESC, target_type COLLATE \"C\", "
                + "target_id COLLATE \"C\"";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, userId);
            try (ResultSet rows = statement.executeQuery()) {
                List<BookmarkRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new BookmarkRecord(
                            rows.getString("user_id"),
                            rows.getString("target_type"),
                            rows.getString("target_id"),
                            rows.getTimestamp("created_at").toInstant(),
                            rows.getTimestamp("updated_at").toInstant()));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure("list bookmarks", exception);
        }
    }

    private List<CommentRecord> queryComments(String sql, String operation, String... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, parameters);
            try (ResultSet rows = statement.executeQuery()) {
                List<CommentRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new CommentRecord(
                            rows.getString("comment_id"),
                            rows.getString("user_id"),
                            rows.getString("target_type"),
                            rows.getString("target_id"),
                            rows.getString("body"),
                            rows.getString("status"),
                            rows.getTimestamp("created_at").toInstant(),
                            rows.getTimestamp("updated_at").toInstant()));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private int count(String sql, String operation, String... parameters) {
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
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            for (int i = 0; i < parameters.length; i++) {
                statement.setObject(i + 1, parameters[i]);
            }
            statement.executeUpdate();
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private static void bind(PreparedStatement statement, String[] parameters) throws SQLException {
        for (int i = 0; i < parameters.length; i++) {
            statement.setString(i + 1, parameters[i]);
        }
    }

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content.
        return new IllegalStateException("The engagement store could not " + operation + ".", exception);
    }
}
