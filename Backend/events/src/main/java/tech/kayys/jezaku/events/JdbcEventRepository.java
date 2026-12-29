package tech.kayys.jezaku.events;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Instance;
import jakarta.enterprise.inject.Typed;
import jakarta.inject.Inject;
import tech.kayys.jezaku.events.EventDtos.GeoPoint;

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
 * PostgreSQL store for events. Selected instead of the in-memory store when the datasource is active (see
 * {@link EventRepositoryProducer}). Every statement is parameterized and runs in its own auto-committed unit.
 * Errors never carry SQL text or row content: invitations and activity rows name users.
 */
@ApplicationScoped
@Typed(JdbcEventRepository.class)
public class JdbcEventRepository implements EventRepository {
    private static final String EVENT_COLUMNS = """
            id, organizer_id, title, description, category, visibility, place_id, latitude, longitude,
            altitude_meters, check_in_radius_meters, starts_at, ends_at, capacity, tags, anchor_ids, status,
            created_at, updated_at""";
    private static final String INVITE_COLUMNS =
            "id, event_id, inviter_id, invitee_user_id, message, status, created_at, updated_at";

    @Inject
    Instance<DataSource> dataSource;

    @Override
    public void saveEvent(EventRecord event) {
        String sql = "INSERT INTO event (" + EVENT_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, "
                + "?, ?, ?, ?) ON CONFLICT (id) DO UPDATE SET organizer_id = EXCLUDED.organizer_id, "
                + "title = EXCLUDED.title, description = EXCLUDED.description, category = EXCLUDED.category, "
                + "visibility = EXCLUDED.visibility, place_id = EXCLUDED.place_id, latitude = EXCLUDED.latitude, "
                + "longitude = EXCLUDED.longitude, altitude_meters = EXCLUDED.altitude_meters, "
                + "check_in_radius_meters = EXCLUDED.check_in_radius_meters, starts_at = EXCLUDED.starts_at, "
                + "ends_at = EXCLUDED.ends_at, capacity = EXCLUDED.capacity, tags = EXCLUDED.tags, "
                + "anchor_ids = EXCLUDED.anchor_ids, status = EXCLUDED.status, created_at = EXCLUDED.created_at, "
                + "updated_at = EXCLUDED.updated_at";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            GeoPoint center = event.center();
            int i = 1;
            statement.setString(i++, event.id());
            statement.setString(i++, event.organizerId());
            statement.setString(i++, event.title());
            statement.setString(i++, event.description() == null ? "" : event.description());
            statement.setString(i++, event.category());
            statement.setString(i++, event.visibility());
            statement.setString(i++, event.placeId());
            statement.setDouble(i++, center.latitude());
            statement.setDouble(i++, center.longitude());
            if (center.altitudeMeters() == null) {
                statement.setNull(i++, Types.DOUBLE);
            } else {
                statement.setDouble(i++, center.altitudeMeters());
            }
            statement.setDouble(i++, event.checkInRadiusMeters());
            statement.setTimestamp(i++, Timestamp.from(event.startsAt()));
            statement.setTimestamp(i++, Timestamp.from(event.endsAt()));
            statement.setInt(i++, event.capacity());
            setTextArray(connection, statement, i++, event.tags());
            setTextArray(connection, statement, i++, event.anchorIds());
            statement.setString(i++, event.status());
            statement.setTimestamp(i++, Timestamp.from(event.createdAt()));
            statement.setTimestamp(i, Timestamp.from(event.updatedAt()));
            statement.executeUpdate();
        } catch (SQLException exception) {
            throw failure("save an event", exception);
        }
    }

    @Override
    public EventRecord findEventById(String eventId) {
        List<EventRecord> found = queryEvents(
                "SELECT " + EVENT_COLUMNS + " FROM event WHERE id = ?", "read an event", eventId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public List<EventRecord> findOpenPublicEvents(Instant endsAfter, String category) {
        String sql = "SELECT " + EVENT_COLUMNS + " FROM event WHERE status = 'scheduled' AND visibility = 'public' "
                + "AND ends_at > ?" + (category == null ? "" : " AND category = ?") + " ORDER BY starts_at, id";
        List<Object> parameters = new ArrayList<>();
        parameters.add(Timestamp.from(endsAfter));
        if (category != null) {
            parameters.add(category);
        }
        return queryEvents(sql, "list open events", parameters.toArray());
    }

    @Override
    public List<EventRecord> findEventsInvolving(String userId) {
        String sql = "SELECT " + EVENT_COLUMNS + " FROM event WHERE organizer_id = ? "
                + "OR EXISTS (SELECT 1 FROM event_rsvp r WHERE r.event_id = event.id AND r.user_id = ?) "
                + "OR EXISTS (SELECT 1 FROM event_invite i WHERE i.event_id = event.id AND i.invitee_user_id = ?) "
                + "ORDER BY starts_at, id";
        return queryEvents(sql, "list a user's events", userId, userId, userId);
    }

    @Override
    public void saveRsvp(RsvpRecord rsvp) {
        String sql = "INSERT INTO event_rsvp (event_id, user_id, status, updated_at) VALUES (?, ?, ?, ?) "
                + "ON CONFLICT (event_id, user_id) DO UPDATE SET status = EXCLUDED.status, "
                + "updated_at = EXCLUDED.updated_at";
        update(sql, "save an RSVP", rsvp.eventId(), rsvp.userId(), rsvp.status(), Timestamp.from(rsvp.updatedAt()));
    }

    @Override
    public RsvpRecord findRsvp(String eventId, String userId) {
        String sql = "SELECT event_id, user_id, status, updated_at FROM event_rsvp WHERE event_id = ? AND user_id = ?";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, eventId);
            statement.setString(2, userId);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next()
                        ? new RsvpRecord(rows.getString("event_id"), rows.getString("user_id"),
                                rows.getString("status"), rows.getTimestamp("updated_at").toInstant())
                        : null;
            }
        } catch (SQLException exception) {
            throw failure("read an RSVP", exception);
        }
    }

    @Override
    public void saveCheckIn(CheckInRecord checkIn) {
        String sql = "INSERT INTO event_check_in (event_id, user_id, distance_meters, checked_in_at) "
                + "VALUES (?, ?, ?, ?) ON CONFLICT (event_id, user_id) DO UPDATE SET "
                + "distance_meters = EXCLUDED.distance_meters, checked_in_at = EXCLUDED.checked_in_at";
        update(sql, "save a check-in", checkIn.eventId(), checkIn.userId(), checkIn.distanceMeters(),
                Timestamp.from(checkIn.checkedInAt()));
    }

    @Override
    public void saveInvite(InviteRecord invite) {
        String sql = "INSERT INTO event_invite (" + INVITE_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (event_id, invitee_user_id) DO UPDATE SET inviter_id = EXCLUDED.inviter_id, "
                + "message = EXCLUDED.message, status = EXCLUDED.status, updated_at = EXCLUDED.updated_at";
        update(sql, "save an invitation", invite.id(), invite.eventId(), invite.inviterId(), invite.inviteeUserId(),
                invite.message() == null ? "" : invite.message(), invite.status(),
                Timestamp.from(invite.createdAt()), Timestamp.from(invite.updatedAt()));
    }

    @Override
    public InviteRecord findInvite(String eventId, String inviteeUserId) {
        List<InviteRecord> found = queryInvites("SELECT " + INVITE_COLUMNS
                + " FROM event_invite WHERE event_id = ? AND invitee_user_id = ?", "read an invitation",
                eventId, inviteeUserId);
        return found.isEmpty() ? null : found.get(0);
    }

    @Override
    public List<InviteRecord> findInvitesByInvitee(String inviteeUserId) {
        return queryInvites("SELECT " + INVITE_COLUMNS + " FROM event_invite WHERE invitee_user_id = ? "
                + "ORDER BY created_at DESC, id", "list a user's invitations", inviteeUserId);
    }

    @Override
    public void saveActivity(EventActivityEvent activity) {
        String sql = "INSERT INTO event_activity (activity_id, event_id, actor_user_id, activity_type, "
                + "target_user_id, detail, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)";
        update(sql, "save event activity", activity.activityId(), activity.eventId(), activity.actorUserId(),
                activity.activityType(), activity.targetUserId() == null ? "" : activity.targetUserId(),
                activity.detail() == null ? "" : activity.detail(), Timestamp.from(activity.createdAt()));
    }

    @Override
    public List<EventActivityEvent> findActivityByEventId(String eventId) {
        String sql = "SELECT activity_id, event_id, actor_user_id, activity_type, target_user_id, detail, created_at "
                + "FROM event_activity WHERE event_id = ? ORDER BY seq";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, eventId);
            try (ResultSet rows = statement.executeQuery()) {
                List<EventActivityEvent> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new EventActivityEvent(
                            rows.getString("activity_id"),
                            rows.getString("event_id"),
                            rows.getString("actor_user_id"),
                            rows.getString("activity_type"),
                            rows.getString("target_user_id"),
                            rows.getString("detail"),
                            rows.getTimestamp("created_at").toInstant()));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure("read event activity", exception);
        }
    }

    @Override
    public EventCounts countParticipation(String eventId) {
        String sql = "SELECT "
                + "(SELECT count(*) FROM event_rsvp WHERE event_id = ? AND status = 'going') AS going, "
                + "(SELECT count(*) FROM event_rsvp WHERE event_id = ? AND status = 'interested') AS interested, "
                + "(SELECT count(*) FROM event_check_in WHERE event_id = ?) AS checked_in, "
                + "(SELECT count(*) FROM event_invite WHERE event_id = ?) AS invitations";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            for (int i = 1; i <= 4; i++) {
                statement.setString(i, eventId);
            }
            try (ResultSet rows = statement.executeQuery()) {
                rows.next();
                return new EventCounts(rows.getInt("going"), rows.getInt("interested"), rows.getInt("checked_in"),
                        rows.getInt("invitations"));
            }
        } catch (SQLException exception) {
            throw failure("count event participation", exception);
        }
    }

    private List<EventRecord> queryEvents(String sql, String operation, Object... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, parameters);
            try (ResultSet rows = statement.executeQuery()) {
                List<EventRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(mapEvent(rows));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private List<InviteRecord> queryInvites(String sql, String operation, Object... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, parameters);
            try (ResultSet rows = statement.executeQuery()) {
                List<InviteRecord> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new InviteRecord(
                            rows.getString("id"),
                            rows.getString("event_id"),
                            rows.getString("inviter_id"),
                            rows.getString("invitee_user_id"),
                            rows.getString("message"),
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

    private void update(String sql, String operation, Object... parameters) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, parameters);
            statement.executeUpdate();
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private static void bind(PreparedStatement statement, Object[] parameters) throws SQLException {
        for (int i = 0; i < parameters.length; i++) {
            statement.setObject(i + 1, parameters[i]);
        }
    }

    private static EventRecord mapEvent(ResultSet rows) throws SQLException {
        double altitude = rows.getDouble("altitude_meters");
        Double altitudeMeters = rows.wasNull() ? null : altitude;
        return new EventRecord(
                rows.getString("id"),
                rows.getString("organizer_id"),
                rows.getString("title"),
                rows.getString("description"),
                rows.getString("category"),
                rows.getString("visibility"),
                rows.getString("place_id"),
                new GeoPoint(rows.getDouble("latitude"), rows.getDouble("longitude"), altitudeMeters),
                rows.getDouble("check_in_radius_meters"),
                rows.getTimestamp("starts_at").toInstant(),
                rows.getTimestamp("ends_at").toInstant(),
                rows.getInt("capacity"),
                textArray(rows, "tags"),
                textArray(rows, "anchor_ids"),
                rows.getString("status"),
                rows.getTimestamp("created_at").toInstant(),
                rows.getTimestamp("updated_at").toInstant());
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
        return new IllegalStateException("The event store could not " + operation + ".", exception);
    }
}
