package tech.kayys.jezaku.profile;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Instance;
import jakarta.enterprise.inject.Typed;
import jakarta.inject.Inject;
import tech.kayys.jezaku.profile.ProfileDtos.ParentalControls;
import tech.kayys.jezaku.profile.ProfileDtos.PrivacySettings;

import javax.sql.DataSource;
import java.sql.Array;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/**
 * PostgreSQL store for profiles. Selected instead of the in-memory store when the datasource is active (see
 * {@link ProfileRepositoryProducer}). Every statement is parameterized and runs in its own auto-committed unit.
 * Errors never carry SQL text or profile content: rows hold an age band and guardian settings.
 */
@ApplicationScoped
@Typed(JdbcProfileRepository.class)
public class JdbcProfileRepository implements ProfileRepository {
    private static final String COLUMNS = """
            user_id, display_name, handle, bio, avatar_url, age_band, interests, location_sharing, show_on_minimap,
            public_location_precision_meters, allow_nearby_discovery, allow_friend_requests, parental_enabled,
            guardian_user_id, daily_minutes_limit, restrict_public_posting, require_guardian_for_friend_requests,
            blocked_categories, quiet_hours_start, quiet_hours_end, created_at, updated_at""";

    @Inject
    Instance<DataSource> dataSource;

    @Override
    public void save(ProfileRecord profile) {
        String sql = "INSERT INTO profile (" + COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, "
                + "?, ?, ?, ?, ?) ON CONFLICT (user_id) DO UPDATE SET display_name = EXCLUDED.display_name, "
                + "handle = EXCLUDED.handle, bio = EXCLUDED.bio, avatar_url = EXCLUDED.avatar_url, "
                + "age_band = EXCLUDED.age_band, interests = EXCLUDED.interests, "
                + "location_sharing = EXCLUDED.location_sharing, show_on_minimap = EXCLUDED.show_on_minimap, "
                + "public_location_precision_meters = EXCLUDED.public_location_precision_meters, "
                + "allow_nearby_discovery = EXCLUDED.allow_nearby_discovery, "
                + "allow_friend_requests = EXCLUDED.allow_friend_requests, "
                + "parental_enabled = EXCLUDED.parental_enabled, guardian_user_id = EXCLUDED.guardian_user_id, "
                + "daily_minutes_limit = EXCLUDED.daily_minutes_limit, "
                + "restrict_public_posting = EXCLUDED.restrict_public_posting, "
                + "require_guardian_for_friend_requests = EXCLUDED.require_guardian_for_friend_requests, "
                + "blocked_categories = EXCLUDED.blocked_categories, "
                + "quiet_hours_start = EXCLUDED.quiet_hours_start, quiet_hours_end = EXCLUDED.quiet_hours_end, "
                + "created_at = EXCLUDED.created_at, updated_at = EXCLUDED.updated_at";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            PrivacySettings privacy = profile.privacy();
            ParentalControls controls = profile.parentalControls();
            int i = 1;
            statement.setString(i++, profile.userId());
            statement.setString(i++, profile.displayName());
            statement.setString(i++, profile.handle());
            statement.setString(i++, profile.bio() == null ? "" : profile.bio());
            statement.setString(i++, profile.avatarUrl() == null ? "" : profile.avatarUrl());
            statement.setString(i++, profile.ageBand());
            setTextArray(connection, statement, i++, profile.interests());
            statement.setString(i++, privacy.locationSharing());
            statement.setBoolean(i++, privacy.showOnMinimap());
            statement.setDouble(i++, privacy.publicLocationPrecisionMeters());
            statement.setBoolean(i++, privacy.allowNearbyDiscovery());
            statement.setBoolean(i++, privacy.allowFriendRequests());
            statement.setBoolean(i++, controls.enabled());
            statement.setString(i++, controls.guardianUserId());
            statement.setInt(i++, controls.dailyMinutesLimit());
            statement.setBoolean(i++, controls.restrictPublicPosting());
            statement.setBoolean(i++, controls.requireGuardianForFriendRequests());
            setTextArray(connection, statement, i++, controls.blockedCategories());
            statement.setString(i++, controls.quietHoursStart());
            statement.setString(i++, controls.quietHoursEnd());
            statement.setTimestamp(i++, Timestamp.from(profile.createdAt()));
            statement.setTimestamp(i, Timestamp.from(profile.updatedAt()));
            statement.executeUpdate();
        } catch (SQLException exception) {
            throw failure("save a profile", exception);
        }
    }

    @Override
    public ProfileRecord findById(String userId) {
        String sql = "SELECT " + COLUMNS + " FROM profile WHERE user_id = ?";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, userId);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next() ? map(rows) : null;
            }
        } catch (SQLException exception) {
            throw failure("read a profile", exception);
        }
    }

    @Override
    public List<ProfileRecord> searchDiscoverable(String lowercaseQuery) {
        // A contains-match on lower-cased text, with the query's own LIKE wildcards escaped.
        String pattern = "%" + escapeLike(lowercaseQuery) + "%";
        String sql = "SELECT " + COLUMNS + " FROM profile WHERE allow_nearby_discovery AND ("
                + "lower(display_name) LIKE ? ESCAPE '\\' OR lower(handle) LIKE ? ESCAPE '\\' "
                + "OR EXISTS (SELECT 1 FROM unnest(interests) AS interest WHERE lower(interest) LIKE ? ESCAPE '\\')) "
                + "ORDER BY display_name COLLATE \"C\", user_id COLLATE \"C\"";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, pattern);
            statement.setString(2, pattern);
            statement.setString(3, pattern);
            try (ResultSet rows = statement.executeQuery()) {
                List<ProfileRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(map(rows));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure("search profiles", exception);
        }
    }

    private static ProfileRecord map(ResultSet rows) throws SQLException {
        return new ProfileRecord(
                rows.getString("user_id"),
                rows.getString("display_name"),
                rows.getString("handle"),
                rows.getString("bio"),
                rows.getString("avatar_url"),
                rows.getString("age_band"),
                textArray(rows, "interests"),
                new PrivacySettings(
                        rows.getString("location_sharing"),
                        rows.getBoolean("show_on_minimap"),
                        rows.getDouble("public_location_precision_meters"),
                        rows.getBoolean("allow_nearby_discovery"),
                        rows.getBoolean("allow_friend_requests")),
                new ParentalControls(
                        rows.getBoolean("parental_enabled"),
                        rows.getString("guardian_user_id"),
                        rows.getInt("daily_minutes_limit"),
                        rows.getBoolean("restrict_public_posting"),
                        rows.getBoolean("require_guardian_for_friend_requests"),
                        textArray(rows, "blocked_categories"),
                        rows.getString("quiet_hours_start"),
                        rows.getString("quiet_hours_end")),
                rows.getTimestamp("created_at").toInstant(),
                rows.getTimestamp("updated_at").toInstant());
    }

    private static String escapeLike(String value) {
        return value.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_");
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

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content.
        return new IllegalStateException("The profile store could not " + operation + ".", exception);
    }
}
