package tech.kayys.jezaku.safety;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Instance;
import jakarta.enterprise.inject.Typed;
import jakarta.inject.Inject;
import tech.kayys.jezaku.safety.SafetyDtos.GeoPoint;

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
 * PostgreSQL store for safety reports, their review history and guardian safety zones. Selected instead of the
 * in-memory store when the datasource is active (see {@link SafetyRepositoryProducer}). Every statement is
 * parameterized and runs in its own auto-committed unit: each repository call changes one row. Errors never
 * carry SQL text, locations or report content.
 */
@ApplicationScoped
@Typed(JdbcSafetyRepository.class)
public class JdbcSafetyRepository implements SafetyRepository {
    private static final String REPORT_COLUMNS = """
            report_id, reporter_id, target_type, target_id, target_user_id, reason, details, evidence_media_ids,
            latitude, longitude, altitude_meters, status, action, reviewer_id, review_notes, created_at, updated_at""";
    private static final String EVENT_COLUMNS = """
            event_id, report_id, reviewer_id, previous_status, next_status, previous_action, next_action, notes,
            created_at""";
    private static final String ZONE_COLUMNS = """
            zone_id, guardian_id, user_id, name, latitude, longitude, altitude_meters, radius_meters, zone_type,
            active, created_at, updated_at""";

    @Inject
    Instance<DataSource> dataSource;

    @Override
    public void saveReport(ReportRecord report) {
        String upsert = "INSERT INTO safety_report (" + REPORT_COLUMNS + ") VALUES ("
                + "?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (report_id) DO UPDATE SET "
                + "reporter_id = EXCLUDED.reporter_id, target_type = EXCLUDED.target_type, "
                + "target_id = EXCLUDED.target_id, target_user_id = EXCLUDED.target_user_id, "
                + "reason = EXCLUDED.reason, details = EXCLUDED.details, "
                + "evidence_media_ids = EXCLUDED.evidence_media_ids, latitude = EXCLUDED.latitude, "
                + "longitude = EXCLUDED.longitude, altitude_meters = EXCLUDED.altitude_meters, "
                + "status = EXCLUDED.status, action = EXCLUDED.action, reviewer_id = EXCLUDED.reviewer_id, "
                + "review_notes = EXCLUDED.review_notes, created_at = EXCLUDED.created_at, "
                + "updated_at = EXCLUDED.updated_at";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(upsert)) {
            List<String> evidence = report.evidenceMediaIds() == null ? List.of() : report.evidenceMediaIds();
            Array evidenceArray = connection.createArrayOf("text", evidence.toArray(new String[0]));
            GeoPoint position = report.position();
            int i = 1;
            statement.setString(i++, report.reportId());
            statement.setString(i++, report.reporterId());
            statement.setString(i++, report.targetType());
            statement.setString(i++, report.targetId());
            statement.setString(i++, orEmpty(report.targetUserId()));
            statement.setString(i++, report.reason());
            statement.setString(i++, orEmpty(report.details()));
            statement.setArray(i++, evidenceArray);
            setNullableDouble(statement, i++, position == null ? null : position.latitude());
            setNullableDouble(statement, i++, position == null ? null : position.longitude());
            setNullableDouble(statement, i++, position == null ? null : position.altitudeMeters());
            statement.setString(i++, report.status());
            statement.setString(i++, report.action());
            statement.setString(i++, orEmpty(report.reviewerId()));
            statement.setString(i++, orEmpty(report.reviewNotes()));
            statement.setTimestamp(i++, Timestamp.from(report.createdAt()));
            statement.setTimestamp(i, Timestamp.from(report.updatedAt()));
            statement.executeUpdate();
            evidenceArray.free();
        } catch (SQLException exception) {
            throw new IllegalStateException("The safety store could not save a report.", exception);
        }
    }

    @Override
    public ReportRecord findReportById(String reportId) {
        String sql = "SELECT " + REPORT_COLUMNS + " FROM safety_report WHERE report_id = ?";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, reportId);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next() ? mapReport(rows) : null;
            }
        } catch (SQLException exception) {
            throw new IllegalStateException("The safety store could not read a report.", exception);
        }
    }

    @Override
    public List<ReportRecord> findAllReports() {
        String sql = "SELECT " + REPORT_COLUMNS + " FROM safety_report ORDER BY created_at, report_id";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql);
                ResultSet rows = statement.executeQuery()) {
            List<ReportRecord> result = new ArrayList<>();
            while (rows.next()) {
                result.add(mapReport(rows));
            }
            return List.copyOf(result);
        } catch (SQLException exception) {
            throw new IllegalStateException("The safety store could not list reports.", exception);
        }
    }

    @Override
    public void saveReviewEvent(SafetyReviewEvent event) {
        String insert = "INSERT INTO safety_review_event (" + EVENT_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (event_id) DO NOTHING";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(insert)) {
            statement.setString(1, event.eventId());
            statement.setString(2, event.reportId());
            statement.setString(3, event.reviewerId());
            statement.setString(4, event.previousStatus());
            statement.setString(5, event.nextStatus());
            statement.setString(6, event.previousAction());
            statement.setString(7, event.nextAction());
            statement.setString(8, orEmpty(event.notes()));
            statement.setTimestamp(9, Timestamp.from(event.createdAt()));
            statement.executeUpdate();
        } catch (SQLException exception) {
            throw new IllegalStateException("The safety store could not save a review event.", exception);
        }
    }

    @Override
    public List<SafetyReviewEvent> findReviewEventsByReportId(String reportId) {
        String sql = "SELECT " + EVENT_COLUMNS + " FROM safety_review_event WHERE report_id = ? ORDER BY seq";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, reportId);
            try (ResultSet rows = statement.executeQuery()) {
                List<SafetyReviewEvent> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(new SafetyReviewEvent(
                            rows.getString("event_id"),
                            rows.getString("report_id"),
                            rows.getString("reviewer_id"),
                            rows.getString("previous_status"),
                            rows.getString("next_status"),
                            rows.getString("previous_action"),
                            rows.getString("next_action"),
                            rows.getString("notes"),
                            instant(rows, "created_at")));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw new IllegalStateException("The safety store could not read review events.", exception);
        }
    }

    @Override
    public void saveZone(SafetyZoneRecord zone) {
        String upsert = "INSERT INTO safety_zone (" + ZONE_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (zone_id) DO UPDATE SET "
                + "guardian_id = EXCLUDED.guardian_id, user_id = EXCLUDED.user_id, name = EXCLUDED.name, "
                + "latitude = EXCLUDED.latitude, longitude = EXCLUDED.longitude, "
                + "altitude_meters = EXCLUDED.altitude_meters, radius_meters = EXCLUDED.radius_meters, "
                + "zone_type = EXCLUDED.zone_type, active = EXCLUDED.active, created_at = EXCLUDED.created_at, "
                + "updated_at = EXCLUDED.updated_at";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(upsert)) {
            int i = 1;
            statement.setString(i++, zone.zoneId());
            statement.setString(i++, zone.guardianId());
            statement.setString(i++, zone.userId());
            statement.setString(i++, zone.name());
            statement.setDouble(i++, zone.center().latitude());
            statement.setDouble(i++, zone.center().longitude());
            setNullableDouble(statement, i++, zone.center().altitudeMeters());
            statement.setDouble(i++, zone.radiusMeters());
            statement.setString(i++, zone.zoneType());
            statement.setBoolean(i++, zone.active());
            statement.setTimestamp(i++, Timestamp.from(zone.createdAt()));
            statement.setTimestamp(i, Timestamp.from(zone.updatedAt()));
            statement.executeUpdate();
        } catch (SQLException exception) {
            throw new IllegalStateException("The safety store could not save a safety zone.", exception);
        }
    }

    @Override
    public SafetyZoneRecord findZoneById(String zoneId) {
        String sql = "SELECT " + ZONE_COLUMNS + " FROM safety_zone WHERE zone_id = ?";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            statement.setString(1, zoneId);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next() ? mapZone(rows) : null;
            }
        } catch (SQLException exception) {
            throw new IllegalStateException("The safety store could not read a safety zone.", exception);
        }
    }

    @Override
    public List<SafetyZoneRecord> findAllZones() {
        String sql = "SELECT " + ZONE_COLUMNS + " FROM safety_zone ORDER BY created_at, zone_id";
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql);
                ResultSet rows = statement.executeQuery()) {
            List<SafetyZoneRecord> result = new ArrayList<>();
            while (rows.next()) {
                result.add(mapZone(rows));
            }
            return List.copyOf(result);
        } catch (SQLException exception) {
            throw new IllegalStateException("The safety store could not list safety zones.", exception);
        }
    }

    @Override
    public boolean deleteZoneById(String zoneId) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement("DELETE FROM safety_zone WHERE zone_id = ?")) {
            statement.setString(1, zoneId);
            return statement.executeUpdate() > 0;
        } catch (SQLException exception) {
            throw new IllegalStateException("The safety store could not delete a safety zone.", exception);
        }
    }

    private static ReportRecord mapReport(ResultSet rows) throws SQLException {
        Array evidenceArray = rows.getArray("evidence_media_ids");
        List<String> evidence = evidenceArray == null
                ? List.of()
                : List.copyOf(Arrays.asList((String[]) evidenceArray.getArray()));
        if (evidenceArray != null) {
            evidenceArray.free();
        }
        double latitude = rows.getDouble("latitude");
        boolean hasPosition = !rows.wasNull();
        double longitude = rows.getDouble("longitude");
        GeoPoint position = hasPosition
                ? new GeoPoint(latitude, longitude, nullableDouble(rows, "altitude_meters"))
                : null;
        return new ReportRecord(
                rows.getString("report_id"),
                rows.getString("reporter_id"),
                rows.getString("target_type"),
                rows.getString("target_id"),
                rows.getString("target_user_id"),
                rows.getString("reason"),
                rows.getString("details"),
                evidence,
                position,
                rows.getString("status"),
                rows.getString("action"),
                rows.getString("reviewer_id"),
                rows.getString("review_notes"),
                instant(rows, "created_at"),
                instant(rows, "updated_at"));
    }

    private static SafetyZoneRecord mapZone(ResultSet rows) throws SQLException {
        return new SafetyZoneRecord(
                rows.getString("zone_id"),
                rows.getString("guardian_id"),
                rows.getString("user_id"),
                rows.getString("name"),
                new GeoPoint(
                        rows.getDouble("latitude"),
                        rows.getDouble("longitude"),
                        nullableDouble(rows, "altitude_meters")),
                rows.getDouble("radius_meters"),
                rows.getString("zone_type"),
                rows.getBoolean("active"),
                instant(rows, "created_at"),
                instant(rows, "updated_at"));
    }

    private static String orEmpty(String value) {
        return value == null ? "" : value;
    }

    private static void setNullableDouble(PreparedStatement statement, int index, Double value) throws SQLException {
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

    private static Instant instant(ResultSet rows, String column) throws SQLException {
        return rows.getTimestamp(column).toInstant();
    }
}
