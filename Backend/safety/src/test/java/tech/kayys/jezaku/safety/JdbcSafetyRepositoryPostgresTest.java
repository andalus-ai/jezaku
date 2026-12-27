package tech.kayys.jezaku.safety;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.safety.SafetyDtos.GeoPoint;
import tech.kayys.jezaku.safety.SafetyDtos.ReportCreateRequest;
import tech.kayys.jezaku.safety.SafetyDtos.ReportResponse;
import tech.kayys.jezaku.safety.SafetyDtos.ReportReviewRequest;
import tech.kayys.jezaku.safety.SafetyDtos.SafetyZoneCreateRequest;
import tech.kayys.jezaku.safety.SafetyDtos.SafetyZoneResponse;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

/**
 * Exercises the PostgreSQL safety store, its Flyway migration and the store selection against a real database.
 * Records written through the repository must read back unchanged, and the service must work on top of it,
 * without demo rows being written into the database.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresSpatialPolicyTestResource.class, restrictToAnnotatedClass = true)
class JdbcSafetyRepositoryPostgresTest {
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);

    @Inject
    SafetyRepository repository;

    @Inject
    JdbcSafetyRepository jdbcRepository;

    @Inject
    SafetyService service;

    private static ReportRecord report(String id, GeoPoint position, List<String> evidence) {
        return new ReportRecord(
                id,
                "reporter_" + id,
                "media",
                "media_" + id,
                "owner_" + id,
                "inappropriate_media",
                "Needs review.",
                evidence,
                position,
                "open",
                "none",
                "",
                "",
                NOW.minusSeconds(60),
                NOW);
    }

    @Test
    void storeFollowsTheActiveDatasource() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through
        // it must be visible to the JDBC store, which an in-memory store would not satisfy.
        String id = "report_" + UUID.randomUUID();
        repository.saveReport(report(id, null, List.of()));
        assertEquals(id, jdbcRepository.findReportById(id).reportId());
    }

    @Test
    void reportRoundTripsWithAndWithoutPositionAndEvidence() {
        String withPosition = "report_" + UUID.randomUUID();
        String withoutPosition = "report_" + UUID.randomUUID();
        ReportRecord first = report(withPosition, new GeoPoint(-6.890620, 107.610790, 742.0), List.of("m1", "m2"));
        ReportRecord second = report(withoutPosition, null, List.of());

        repository.saveReport(first);
        repository.saveReport(second);

        assertEquals(first, repository.findReportById(withPosition));
        assertEquals(second, repository.findReportById(withoutPosition));
        assertNull(repository.findReportById("report_missing"));
    }

    @Test
    void positionWithoutAltitudeKeepsAltitudeNull() {
        String id = "report_" + UUID.randomUUID();
        repository.saveReport(report(id, new GeoPoint(-6.89, 107.61, null), List.of()));

        assertNull(repository.findReportById(id).position().altitudeMeters());
    }

    @Test
    void savingAReportAgainUpdatesItInPlace() {
        String id = "report_" + UUID.randomUUID();
        ReportRecord original = report(id, null, List.of());
        repository.saveReport(original);

        ReportRecord reviewed = original.withReview("resolved", "hide_content", "moderator_1", "Hidden.", NOW.plusSeconds(5));
        repository.saveReport(reviewed);

        assertEquals(reviewed, repository.findReportById(id));
        assertEquals(1, repository.findAllReports().stream().filter(r -> r.reportId().equals(id)).count());
    }

    @Test
    void reviewEventsKeepInsertionOrderPerReport() {
        String id = "report_" + UUID.randomUUID();
        repository.saveReport(report(id, null, List.of()));
        SafetyReviewEvent first = event(id, "open", "in_review", "none", "none");
        SafetyReviewEvent second = event(id, "in_review", "resolved", "none", "hide_content");
        // The later event has the earlier timestamp: order must follow insertion, not the clock.
        SafetyReviewEvent secondEarlier = new SafetyReviewEvent(
                second.eventId(), id, second.reviewerId(), second.previousStatus(), second.nextStatus(),
                second.previousAction(), second.nextAction(), second.notes(), NOW.minusSeconds(3_600));
        repository.saveReviewEvent(first);
        repository.saveReviewEvent(secondEarlier);

        assertEquals(List.of(first, secondEarlier), repository.findReviewEventsByReportId(id));
        assertTrue(repository.findReviewEventsByReportId("report_missing").isEmpty());
    }

    @Test
    void savingTheSameReviewEventTwiceStoresItOnce() {
        String id = "report_" + UUID.randomUUID();
        repository.saveReport(report(id, null, List.of()));
        SafetyReviewEvent event = event(id, "open", "resolved", "none", "none");

        repository.saveReviewEvent(event);
        repository.saveReviewEvent(event);

        assertEquals(List.of(event), repository.findReviewEventsByReportId(id));
    }

    @Test
    void zoneRoundTripsUpdatesAndDeletes() {
        String id = "zone_" + UUID.randomUUID();
        SafetyZoneRecord zone = new SafetyZoneRecord(
                id, "guardian_1", "child_1", "Quiet Library",
                new GeoPoint(-6.890620, 107.610790, null), 75.0, "quiet_area", true, NOW.minusSeconds(60), NOW);

        repository.saveZone(zone);
        assertEquals(zone, repository.findZoneById(id));

        SafetyZoneRecord inactive = new SafetyZoneRecord(
                id, "guardian_1", "child_1", "Quiet Library",
                new GeoPoint(-6.890620, 107.610790, 741.5), 80.0, "quiet_area", false, zone.createdAt(), NOW.plusSeconds(1));
        repository.saveZone(inactive);
        assertEquals(inactive, repository.findZoneById(id));
        assertTrue(repository.findAllZones().contains(inactive));

        assertTrue(repository.deleteZoneById(id));
        assertFalse(repository.deleteZoneById(id));
        assertNull(repository.findZoneById(id));
    }

    @Test
    void reportsAndZonesSurviveAServiceRestart() {
        // A restart keeps nothing but the database, so a fresh service over the same store must see the data.
        ReportResponse created = service.createReport(new ReportCreateRequest(
                "reporter_svc", "media", "media_svc", "owner_svc", "spam", "Looks like spam.",
                List.of("media_svc"), new GeoPoint(-6.89, 107.61, null))).await().indefinitely();
        SafetyZoneResponse zone = service.createZone(new SafetyZoneCreateRequest(
                "guardian_svc", "child_svc", "School", new GeoPoint(-6.89, 107.61, null), 120.0, "safe_area", true))
                .await().indefinitely();

        SafetyService restarted = new SafetyService();
        restarted.repository = jdbcRepository;
        ReportResponse review = restarted.review(created.reportId(),
                new ReportReviewRequest("moderator_svc", "resolved", "hide_content", "Checked.")).await().indefinitely();

        assertEquals("resolved", review.status());
        assertEquals("resolved", restarted.report(created.reportId()).await().indefinitely().status());
        assertEquals(1, restarted.reviewHistory(created.reportId(), "moderator_svc").await().indefinitely().events().size());
        assertEquals(1, restarted.userZones("child_svc").await().indefinitely().zones().size());
        assertEquals(zone.zoneId(), restarted.userZones("child_svc").await().indefinitely().zones().get(0).zoneId());
    }

    @Test
    void demoDataIsNotWrittenIntoARealDatabase() {
        assertNull(jdbcRepository.findReportById("report_seed_media"));
        assertNull(jdbcRepository.findZoneById("zone_seed_campus_safe"));
    }

    private static SafetyReviewEvent event(String reportId, String prevStatus, String nextStatus,
            String prevAction, String nextAction) {
        return new SafetyReviewEvent(
                "safety_review_" + UUID.randomUUID(), reportId, "moderator_1", prevStatus, nextStatus,
                prevAction, nextAction, "Note.", NOW);
    }
}
