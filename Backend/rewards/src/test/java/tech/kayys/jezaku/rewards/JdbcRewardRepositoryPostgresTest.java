package tech.kayys.jezaku.rewards;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Exercises the PostgreSQL reward store, its Flyway migration and the store selection against a real database.
 * Records written through the repository must read back unchanged.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresRewardTestResource.class, restrictToAnnotatedClass = true)
class JdbcRewardRepositoryPostgresTest {
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);

    @Inject
    RewardRepository repository;

    @Inject
    JdbcRewardRepository jdbcRepository;

    @Inject
    RewardService service;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private static RewardEventRecord event(String user, String action, String source, int xp, Instant occurredAt) {
        return new RewardEventRecord(id("reward_event"), user, action, "memory", source, xp, occurredAt, NOW);
    }

    @Test
    void storeIsTheDatabaseStoreAndDemoUsersAreNotWrittenToIt() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through
        // it must be visible to the JDBC store, which an in-memory store would not satisfy.
        String user = id("user_probe");
        repository.saveEventIfAbsent(event(user, "memory_created", id("memory"), 40, NOW));

        assertEquals(1, jdbcRepository.findEventsByUser(user).size());
        assertEquals(List.of(), jdbcRepository.findEventsByUser("user_current"));
        assertEquals(List.of(), jdbcRepository.findEventsByUser("user_rooftop"));
        assertEquals(List.of(), jdbcRepository.findBadgesByUser("user_current"));
    }

    @Test
    void eventRoundTripsAndASecondReportOfTheSameSourceIsRefused() {
        String user = id("user_dup");
        String source = id("memory");
        RewardEventRecord first = event(user, "memory_created", source, 40, NOW.minusSeconds(30));

        assertTrue(repository.saveEventIfAbsent(first));
        assertFalse(repository.saveEventIfAbsent(event(user, "memory_created", source, 40, NOW)));

        assertEquals(first, repository.findEvent(user, "memory_created", "memory", source));
        assertEquals(List.of(first), repository.findEventsByUser(user));
        assertNull(repository.findEvent(user, "memory_created", "memory", id("memory")));
        // A different user or action may earn the same source again.
        assertTrue(repository.saveEventIfAbsent(event(id("user_other"), "memory_created", source, 40, NOW)));
        assertTrue(repository.saveEventIfAbsent(event(user, "helpful_comment", source, 15, NOW)));
    }

    @Test
    void concurrentReportsOfOneSourceEventAwardItExactlyOnce() throws Exception {
        String user = id("user_race");
        String source = id("memory");
        int threads = 8;
        CountDownLatch start = new CountDownLatch(1);
        AtomicInteger stored = new AtomicInteger();
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        try {
            List<Future<?>> futures = new java.util.ArrayList<>();
            for (int i = 0; i < threads; i++) {
                futures.add(pool.submit(() -> {
                    start.await();
                    if (repository.saveEventIfAbsent(event(user, "memory_created", source, 40, NOW))) {
                        stored.incrementAndGet();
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

        assertEquals(1, stored.get());
        assertEquals(1, repository.findEventsByUser(user).size());
    }

    @Test
    void badgesAreAwardedOnceAndListedNewestFirst() {
        String user = id("user_badge");
        BadgeRecord older = new BadgeRecord(user, "badge_first_memory", "First Memory", "d1", "memory", NOW);
        BadgeRecord newer = new BadgeRecord(user, "badge_safety_helper", "Safety Helper", "d2", "safety",
                NOW.plusSeconds(60));

        assertTrue(repository.saveBadgeIfAbsent(older));
        assertTrue(repository.saveBadgeIfAbsent(newer));
        assertFalse(repository.saveBadgeIfAbsent(new BadgeRecord(user, "badge_first_memory", "Changed", "x",
                "memory", NOW.plusSeconds(999))));

        assertEquals(List.of(newer, older), repository.findBadgesByUser(user));
        assertEquals(List.of(), repository.findBadgesByUser(id("nobody")));
    }

    @Test
    void leaderboardSumsXpPerUserRanksByXpThenIdAndHonoursTheWindowAndLimit() {
        // The database is shared by the tests of this class, so rank only users made for this test by giving
        // them more XP than anyone else could have earned elsewhere in the class.
        String tag = id("lb");
        String rich = tag + "_a_rich";
        String tieB = tag + "_c_tie";
        String tieA = tag + "_b_tie";
        String stale = tag + "_d_stale";
        for (int i = 0; i < 3; i++) {
            repository.saveEventIfAbsent(event(rich, "memory_created", "m" + i, 100_000, NOW.minusSeconds(60)));
        }
        repository.saveEventIfAbsent(event(tieB, "memory_created", "m", 90_000, NOW.minusSeconds(60)));
        repository.saveEventIfAbsent(event(tieA, "memory_created", "m", 90_000, NOW.minusSeconds(60)));
        repository.saveEventIfAbsent(event(stale, "memory_created", "m", 80_000, NOW.minus(30, ChronoUnit.DAYS)));

        List<RewardUserXp> all = repository.topUsersByXp(null, 4);
        assertEquals(List.of(rich, tieA, tieB, stale), all.stream().map(RewardUserXp::userId).toList());
        assertEquals(300_000, all.get(0).xp());
        assertEquals(List.of(rich, tieA), repository.topUsersByXp(null, 2).stream().map(RewardUserXp::userId).toList());

        Instant weekAgo = NOW.minus(7, ChronoUnit.DAYS);
        List<String> weekly = repository.topUsersByXp(weekAgo, 3).stream().map(RewardUserXp::userId).toList();
        assertEquals(List.of(rich, tieA, tieB), weekly);
    }

    @Test
    void serviceAwardsXpAndBadgesThroughTheDatabaseAndAnswersDuplicatesWithoutMoreXp() {
        String user = id("user_service");
        String source = id("memory");
        var request = new RewardDtos.RewardEventRequest(user, "memory_created", "memory", source, null);

        var first = service.recordEvent(request).await().indefinitely();
        var second = service.recordEvent(request).await().indefinitely();

        assertEquals(40, first.xpAwarded());
        assertFalse(first.duplicate());
        assertEquals(List.of("badge_first_memory"), first.badgesAwarded().stream().map(b -> b.badgeId()).toList());
        assertTrue(second.duplicate());
        assertEquals(0, second.xpAwarded());
        assertEquals(40, second.totalXp());

        var profile = service.profile(user).await().indefinitely();
        assertEquals(40, profile.totalXp());
        assertEquals(1, profile.badgeCount());
        assertEquals(1, profile.recentEvents().size());
    }
}
