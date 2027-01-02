package tech.kayys.jezaku.identity;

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
 * PostgreSQL store for identity. Selected instead of the in-memory store when the datasource is active (see
 * {@link IdentityRepositoryProducer}); the schema is created by this module's Flyway migrations. Every statement is
 * parameterized. Errors never carry SQL text, credentials, hashes or personal data.
 *
 * <p>The decisions that guard access are single statements: registration relies on the unique email and username
 * indexes, and revoking a session is a conditional update, so of two concurrent refreshes with the same token only one
 * sees {@code true}.
 */
@ApplicationScoped
@Typed(JdbcIdentityRepository.class)
public class JdbcIdentityRepository implements IdentityRepository {
    private static final String ACCOUNT_COLUMNS =
            "user_id, email, username, password_hash, display_name, age_band, status, email_verified, "
                    + "guardian_user_id, created_at, updated_at";
    private static final String SESSION_COLUMNS =
            "session_id, user_id, refresh_token_hash, device_id, issued_at, expires_at, refresh_expires_at, revoked";
    private static final String LINK_COLUMNS =
            "link_id, child_user_id, guardian_user_id, guardian_email, note, status, created_at, updated_at";
    private static final String DEVICE_COLUMNS =
            "user_id, device_id, platform, device_name, trusted, created_at, updated_at";

    @Inject
    Instance<DataSource> dataSource;

    // ---- accounts

    @Override
    public AccountInsert insertAccount(AccountRecord account) {
        int inserted = executeUpdate("INSERT INTO identity_account (" + ACCOUNT_COLUMNS + ") "
                + "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING", "save an account",
                account.userId(), account.email(), account.username(), account.password(), account.displayName(),
                account.ageBand(), account.status(), account.emailVerified(), account.guardianUserId(),
                ts(account.createdAt()), ts(account.updatedAt()));
        if (inserted == 1) {
            return AccountInsert.CREATED;
        }
        return findAccountByEmail(account.email()) != null ? AccountInsert.EMAIL_TAKEN : AccountInsert.USERNAME_TAKEN;
    }

    @Override
    public AccountRecord findAccountById(String userId) {
        return first(query("SELECT " + ACCOUNT_COLUMNS + " FROM identity_account WHERE user_id = ?",
                "read an account", JdbcIdentityRepository::account, userId));
    }

    @Override
    public AccountRecord findAccountByEmail(String email) {
        return first(query("SELECT " + ACCOUNT_COLUMNS + " FROM identity_account WHERE email = ?",
                "read an account", JdbcIdentityRepository::account, email));
    }

    @Override
    public AccountRecord findAccountByUsername(String username) {
        return first(query("SELECT " + ACCOUNT_COLUMNS + " FROM identity_account WHERE username = ?",
                "read an account", JdbcIdentityRepository::account, username));
    }

    @Override
    public AccountRecord updateAccountStatus(String userId, String status, Instant updatedAt) {
        return first(query("UPDATE identity_account SET status = ?, updated_at = ? WHERE user_id = ? RETURNING "
                + ACCOUNT_COLUMNS, "update an account", JdbcIdentityRepository::account,
                status, ts(updatedAt), userId));
    }

    @Override
    public void updateAccountPassword(String userId, String passwordHash, Instant updatedAt) {
        executeUpdate("UPDATE identity_account SET password_hash = ?, updated_at = ? WHERE user_id = ?",
                "update an account", passwordHash, ts(updatedAt), userId);
    }

    // ---- sessions

    @Override
    public void saveSession(SessionRecord session) {
        executeUpdate("INSERT INTO identity_session (" + SESSION_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                "save a session", session.sessionId(), session.userId(), session.refreshTokenHash(),
                session.deviceId(), ts(session.issuedAt()), ts(session.expiresAt()), ts(session.refreshExpiresAt()),
                session.revoked());
    }

    @Override
    public SessionRecord findSessionById(String sessionId) {
        return first(query("SELECT " + SESSION_COLUMNS + " FROM identity_session WHERE session_id = ?",
                "read a session", JdbcIdentityRepository::session, sessionId));
    }

    @Override
    public SessionRecord findSessionByRefreshTokenHash(String refreshTokenHash) {
        return first(query("SELECT " + SESSION_COLUMNS + " FROM identity_session WHERE refresh_token_hash = ?",
                "read a session", JdbcIdentityRepository::session, refreshTokenHash));
    }

    @Override
    public List<SessionRecord> findSessionsByUser(String userId, int limit) {
        return query("SELECT " + SESSION_COLUMNS + " FROM identity_session WHERE user_id = ? "
                + "ORDER BY issued_at DESC, session_id LIMIT ?", "list sessions", JdbcIdentityRepository::session,
                userId, Math.max(limit, 0));
    }

    @Override
    public boolean revokeSessionIfActive(String sessionId) {
        return executeUpdate("UPDATE identity_session SET revoked = true WHERE session_id = ? AND NOT revoked",
                "revoke a session", sessionId) == 1;
    }

    @Override
    public int countActiveSessions(String userId, Instant now) {
        return count("SELECT count(*) FROM identity_session WHERE user_id = ? AND NOT revoked AND expires_at > ?",
                "count sessions", userId, ts(now));
    }

    // ---- guardian links

    @Override
    public void saveGuardianLink(GuardianLinkRecord link) {
        executeUpdate("INSERT INTO identity_guardian_link (" + LINK_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                "save a guardian link", link.id(), link.childUserId(), link.guardianUserId(), link.guardianEmail(),
                link.note(), link.status(), ts(link.createdAt()), ts(link.updatedAt()));
    }

    @Override
    public GuardianLinkRecord findGuardianLink(String linkId) {
        return first(query("SELECT " + LINK_COLUMNS + " FROM identity_guardian_link WHERE link_id = ?",
                "read a guardian link", JdbcIdentityRepository::link, linkId));
    }

    @Override
    public List<GuardianLinkRecord> findGuardianLinksByUser(String userId) {
        return query("SELECT " + LINK_COLUMNS + " FROM identity_guardian_link "
                + "WHERE child_user_id = ? OR guardian_user_id = ? ORDER BY created_at DESC, link_id",
                "list guardian links", JdbcIdentityRepository::link, userId, userId);
    }

    @Override
    public GuardianLinkRecord approveGuardianLinkIfPending(String linkId, String guardianUserId, Instant now) {
        try (Connection connection = dataSource.get().getConnection()) {
            connection.setAutoCommit(false);
            try {
                GuardianLinkRecord approved;
                try (PreparedStatement statement = connection.prepareStatement(
                        "UPDATE identity_guardian_link SET status = 'approved', guardian_user_id = ?, updated_at = ? "
                                + "WHERE link_id = ? AND status = 'pending' RETURNING " + LINK_COLUMNS)) {
                    statement.setString(1, guardianUserId);
                    statement.setTimestamp(2, ts(now));
                    statement.setString(3, linkId);
                    try (ResultSet rows = statement.executeQuery()) {
                        approved = rows.next() ? link(rows) : null;
                    }
                }
                if (approved != null) {
                    try (PreparedStatement statement = connection.prepareStatement(
                            "UPDATE identity_account SET guardian_user_id = ?, updated_at = ? WHERE user_id = ?")) {
                        statement.setString(1, guardianUserId);
                        statement.setTimestamp(2, ts(now));
                        statement.setString(3, approved.childUserId());
                        statement.executeUpdate();
                    }
                }
                connection.commit();
                return approved;
            } catch (SQLException | RuntimeException exception) {
                connection.rollback();
                throw exception;
            }
        } catch (SQLException exception) {
            throw failure("approve a guardian link", exception);
        }
    }

    // ---- trusted devices

    @Override
    public TrustedDeviceRecord upsertTrustedDevice(TrustedDeviceRecord device) {
        return first(query("INSERT INTO identity_trusted_device (" + DEVICE_COLUMNS + ") "
                + "VALUES (?, ?, ?, ?, ?, ?, ?) ON CONFLICT (user_id, device_id) DO UPDATE SET "
                + "platform = EXCLUDED.platform, device_name = EXCLUDED.device_name, trusted = EXCLUDED.trusted, "
                + "updated_at = EXCLUDED.updated_at RETURNING " + DEVICE_COLUMNS, "save a trusted device",
                JdbcIdentityRepository::device, device.userId(), device.deviceId(), device.platform(),
                device.deviceName(), device.trusted(), ts(device.createdAt()), ts(device.updatedAt())));
    }

    @Override
    public TrustedDeviceRecord findTrustedDevice(String userId, String deviceId) {
        return first(query("SELECT " + DEVICE_COLUMNS + " FROM identity_trusted_device "
                + "WHERE user_id = ? AND device_id = ?", "read a trusted device", JdbcIdentityRepository::device,
                userId, deviceId));
    }

    @Override
    public List<TrustedDeviceRecord> findTrustedDevicesByUser(String userId) {
        return query("SELECT " + DEVICE_COLUMNS + " FROM identity_trusted_device WHERE user_id = ? "
                + "ORDER BY updated_at DESC, device_id", "list trusted devices", JdbcIdentityRepository::device,
                userId);
    }

    @Override
    public TrustedDeviceRecord untrustDevice(String userId, String deviceId, Instant updatedAt) {
        return first(query("UPDATE identity_trusted_device SET trusted = false, updated_at = ? "
                + "WHERE user_id = ? AND device_id = ? RETURNING " + DEVICE_COLUMNS, "update a trusted device",
                JdbcIdentityRepository::device, ts(updatedAt), userId, deviceId));
    }

    @Override
    public int countTrustedDevices(String userId) {
        return count("SELECT count(*) FROM identity_trusted_device WHERE user_id = ? AND trusted",
                "count trusted devices", userId);
    }

    // ---- row mapping

    private static AccountRecord account(ResultSet rows) throws SQLException {
        return new AccountRecord(
                rows.getString("user_id"),
                rows.getString("email"),
                rows.getString("username"),
                rows.getString("password_hash"),
                rows.getString("display_name"),
                rows.getString("age_band"),
                rows.getString("status"),
                rows.getBoolean("email_verified"),
                rows.getString("guardian_user_id"),
                rows.getTimestamp("created_at").toInstant(),
                rows.getTimestamp("updated_at").toInstant());
    }

    private static SessionRecord session(ResultSet rows) throws SQLException {
        return new SessionRecord(
                rows.getString("session_id"),
                rows.getString("user_id"),
                rows.getString("refresh_token_hash"),
                rows.getString("device_id"),
                rows.getTimestamp("issued_at").toInstant(),
                rows.getTimestamp("expires_at").toInstant(),
                rows.getTimestamp("refresh_expires_at").toInstant(),
                rows.getBoolean("revoked"));
    }

    private static GuardianLinkRecord link(ResultSet rows) throws SQLException {
        return new GuardianLinkRecord(
                rows.getString("link_id"),
                rows.getString("child_user_id"),
                rows.getString("guardian_user_id"),
                rows.getString("guardian_email"),
                rows.getString("note"),
                rows.getString("status"),
                rows.getTimestamp("created_at").toInstant(),
                rows.getTimestamp("updated_at").toInstant());
    }

    private static TrustedDeviceRecord device(ResultSet rows) throws SQLException {
        return new TrustedDeviceRecord(
                rows.getString("user_id"),
                rows.getString("device_id"),
                rows.getString("platform"),
                rows.getString("device_name"),
                rows.getBoolean("trusted"),
                rows.getTimestamp("created_at").toInstant(),
                rows.getTimestamp("updated_at").toInstant());
    }

    // ---- plumbing

    @FunctionalInterface
    private interface RowMapper<T> {
        T map(ResultSet rows) throws SQLException;
    }

    private static Timestamp ts(Instant instant) {
        return Timestamp.from(instant);
    }

    private static <T> T first(List<T> rows) {
        return rows.isEmpty() ? null : rows.get(0);
    }

    private static void bind(PreparedStatement statement, Object[] parameters) throws SQLException {
        for (int i = 0; i < parameters.length; i++) {
            statement.setObject(i + 1, parameters[i]);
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
        // Deliberately no SQL, parameters, row content or cause: rows hold credentials and personal data, and driver
        // messages for constraint violations quote the offending values (an email address, say). The SQLSTATE is
        // enough to tell the failure class apart in the logs.
        return new IllegalStateException(
                "The identity store could not " + operation + " (SQLSTATE " + exception.getSQLState() + ").");
    }
}
