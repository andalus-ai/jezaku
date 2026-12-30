package tech.kayys.jezaku.journeys;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.journeys.JourneyDtos.CheckpointCompleteRequest;
import tech.kayys.jezaku.journeys.JourneyDtos.GeoPoint;
import tech.kayys.jezaku.journeys.JourneyDtos.JourneyStartRequest;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Exercises the PostgreSQL journey store, its Flyway migration and the store selection against a real database,
 * including the operations that two requests could attempt at once.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresJourneyTestResource.class, restrictToAnnotatedClass = true)
class JdbcJourneyRepositoryPostgresTest {
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);

    @Inject
    JourneyRepository repository;

    @Inject
    JdbcJourneyRepository jdbcRepository;

    @Inject
    JourneyService service;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private static SessionRecord session(String sessionId, String user, Instant startedAt) {
        return new SessionRecord(sessionId, "journey_seed_anchor_loop", user, "active", Map.of(), startedAt,
                startedAt, null);
    }

    @Test
    void storeIsTheDatabaseStore() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through
        // it must be visible to the JDBC store, which an in-memory store would not satisfy.
        String sessionId = id("journey_session_probe");
        repository.saveSession(session(sessionId, id("user"), NOW));

        assertEquals(sessionId, jdbcRepository.findSession(sessionId).sessionId());
    }

    @Test
    void sessionRoundTripsWithItsCheckpoints() {
        String sessionId = id("journey_session");
        String user = id("user");
        SessionRecord started = session(sessionId, user, NOW.minusSeconds(60));
        repository.saveSession(started);
        assertEquals(started, repository.findSession(sessionId));
        assertNull(repository.findSession(id("journey_session_missing")));

        assertTrue(repository.saveCheckpointCompletion(sessionId, "checkpoint_courtyard", NOW.minusSeconds(30)));
        assertFalse(repository.saveCheckpointCompletion(sessionId, "checkpoint_courtyard", NOW));
        assertTrue(repository.saveCheckpointCompletion(sessionId, "checkpoint_rooftop", NOW.minusSeconds(10)));

        assertTrue(repository.updateActiveSession(sessionId, "completed", NOW, NOW));
        SessionRecord read = repository.findSession(sessionId);
        assertEquals("completed", read.status());
        assertEquals(NOW, read.completedAt());
        assertEquals(NOW, read.updatedAt());
        assertEquals(NOW.minusSeconds(60), read.startedAt());
        assertEquals(Map.of("checkpoint_courtyard", NOW.minusSeconds(30), "checkpoint_rooftop", NOW.minusSeconds(10)),
                read.completedCheckpoints());
    }

    @Test
    void onlyAnActiveSessionLeavesTheActiveStateAndCompletionTimeSurvivesLaterUpdates() {
        String sessionId = id("journey_session");
        repository.saveSession(session(sessionId, id("user"), NOW));

        assertTrue(repository.updateActiveSession(sessionId, "active", NOW.plusSeconds(1), null));
        assertNull(repository.findSession(sessionId).completedAt());
        assertTrue(repository.updateActiveSession(sessionId, "abandoned", NOW.plusSeconds(2), null));
        assertFalse(repository.updateActiveSession(sessionId, "completed", NOW.plusSeconds(3), NOW.plusSeconds(3)));
        assertFalse(repository.updateActiveSession(id("journey_session_missing"), "abandoned", NOW, null));

        SessionRecord read = repository.findSession(sessionId);
        assertEquals("abandoned", read.status());
        assertNull(read.completedAt());
        assertEquals(NOW.plusSeconds(2), read.updatedAt());
    }

    @Test
    void sessionsAreListedNewestFirstPerUserWithTheirCheckpoints() {
        String user = id("user");
        String older = id("journey_session_a");
        String newer = id("journey_session_b");
        repository.saveSession(session(older, user, NOW.minusSeconds(100)));
        repository.saveSession(session(newer, user, NOW));
        repository.saveSession(session(id("journey_session_other"), id("user_other"), NOW));
        repository.saveCheckpointCompletion(newer, "checkpoint_courtyard", NOW);

        List<SessionRecord> sessions = repository.findSessionsByUser(user);
        assertEquals(List.of(newer, older), sessions.stream().map(SessionRecord::sessionId).toList());
        assertEquals(Map.of("checkpoint_courtyard", NOW), sessions.get(0).completedCheckpoints());
        assertEquals(Map.of(), sessions.get(1).completedCheckpoints());
        assertEquals(List.of(), repository.findSessionsByUser(id("nobody")));
    }

    @Test
    void checkpointCompletionsAndBadgesFromConcurrentRequestsAreAppliedOnce() throws Exception {
        String sessionId = id("journey_session_race");
        String user = id("user_race");
        repository.saveSession(session(sessionId, user, NOW));
        int threads = 8;
        CountDownLatch start = new CountDownLatch(1);
        AtomicInteger newCheckpoints = new AtomicInteger();
        AtomicInteger newBadges = new AtomicInteger();
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        try {
            List<Future<?>> futures = new ArrayList<>();
            for (int i = 0; i < threads; i++) {
                futures.add(pool.submit(() -> {
                    start.await();
                    if (repository.saveCheckpointCompletion(sessionId, "checkpoint_courtyard", NOW)) {
                        newCheckpoints.incrementAndGet();
                    }
                    if (repository.saveBadgeIfAbsent(
                            new BadgeRecord(user, "badge_anchor_loop", "Anchor Loop Finisher", "journey_x", NOW))) {
                        newBadges.incrementAndGet();
                    }
                    return null;
                }));
            }
            start.countDown();
            for (Future<?> future : futures) {
                future.get();
            }
        } finally {
            pool.shutdownNow();
        }

        assertEquals(1, newCheckpoints.get());
        assertEquals(1, newBadges.get());
        assertEquals(1, repository.findSession(sessionId).completedCheckpoints().size());
        assertEquals(1, repository.findBadgesByUser(user).size());
    }

    @Test
    void badgesAreAwardedOnceAndListedNewestFirst() {
        String user = id("user_badge");
        BadgeRecord older = new BadgeRecord(user, "badge_anchor_loop", "Anchor Loop Finisher", "journey_a", NOW);
        BadgeRecord newer = new BadgeRecord(user, "badge_photo_scout", "Photo Scout", "journey_b",
                NOW.plusSeconds(60));

        assertTrue(repository.saveBadgeIfAbsent(older));
        assertTrue(repository.saveBadgeIfAbsent(newer));
        assertFalse(repository.saveBadgeIfAbsent(new BadgeRecord(user, "badge_anchor_loop", "Changed", "journey_c",
                NOW.plusSeconds(999))));

        assertEquals(older, repository.findBadge(user, "badge_anchor_loop"));
        assertNull(repository.findBadge(user, "badge_missing"));
        assertEquals(List.of(newer, older), repository.findBadgesByUser(user));
    }

    @Test
    void aWholeJourneyRunsThroughTheServiceAndTheDatabase() {
        String user = id("user_run");
        GeoPoint courtyard = new GeoPoint(-6.890620, 107.610790, null);
        GeoPoint rooftop = new GeoPoint(-6.890580, 107.610970, null);

        var started = service.start("journey_seed_anchor_loop", new JourneyStartRequest(user)).await().indefinitely();
        String sessionId = started.sessionId();
        service.completeCheckpoint(sessionId, "checkpoint_courtyard", new CheckpointCompleteRequest(user, courtyard, null, null))
                .await().indefinitely();
        service.completeCheckpoint(sessionId, "checkpoint_rooftop", new CheckpointCompleteRequest(user, rooftop, null, null))
                .await().indefinitely();
        var done = service.completeCheckpoint(sessionId, "checkpoint_event_start",
                new CheckpointCompleteRequest(user, courtyard, null, null)).await().indefinitely();

        assertEquals("completed", done.status());
        assertEquals(3, done.completedCount());
        assertEquals("badge_anchor_loop", done.awardedBadge().badgeId());
        assertEquals(1, service.userJourneys(user).await().indefinitely().count());
        assertEquals(1, service.userBadges(user).await().indefinitely().count());
    }
}
