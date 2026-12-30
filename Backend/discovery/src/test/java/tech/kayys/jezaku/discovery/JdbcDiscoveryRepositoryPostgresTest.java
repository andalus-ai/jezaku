package tech.kayys.jezaku.discovery;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.discovery.DiscoveryDtos.FeedbackRequest;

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

/**
 * Exercises the PostgreSQL feedback store, its Flyway migration and the store selection against a real database,
 * including concurrent feedback from one user.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresDiscoveryTestResource.class, restrictToAnnotatedClass = true)
class JdbcDiscoveryRepositoryPostgresTest {
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);

    @Inject
    DiscoveryRepository repository;

    @Inject
    JdbcDiscoveryRepository jdbcRepository;

    @Inject
    DiscoveryService service;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    @Test
    void storeIsTheDatabaseStoreAndTheDemoCatalogIsNotServed() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through
        // it must be visible to the JDBC store, which an in-memory store would not satisfy.
        String user = id("user_probe");
        repository.upsertFeedback(user, "memory", id("memory"), "saved", NOW);
        assertEquals(1, jdbcRepository.findActionsByUser(user).size());

        // With a database the invented demo places are not loaded: nothing to discover until real content is indexed.
        var nearby = service.nearby(-6.890620, 107.610790, 5_000.0, user, null).await().indefinitely();
        assertEquals(0, nearby.count());
        assertEquals(0, service.search("courtyard", null, null, null).await().indefinitely().count());
    }

    @Test
    void feedbackRoundTripsReplacesTheActionAndKeepsTheCreationTime() {
        String user = id("user");
        String target = id("memory");

        FeedbackRecord first = repository.upsertFeedback(user, "memory", target, "viewed", NOW);
        FeedbackRecord second = repository.upsertFeedback(user, "memory", target, "hidden", NOW.plusSeconds(30));

        assertEquals(new FeedbackRecord(user, "memory", target, "viewed", NOW, NOW), first);
        assertEquals(new FeedbackRecord(user, "memory", target, "hidden", NOW, NOW.plusSeconds(30)), second);
        assertEquals(second, repository.findFeedback(user, "memory", target));
        assertNull(repository.findFeedback(user, "memory", id("memory_other")));
        assertNull(repository.findFeedback(id("user_other"), "memory", target));
    }

    @Test
    void actionsAreListedPerUserKeyedByTypeAndTarget() {
        String user = id("user");
        String memory = id("memory");
        String event = id("event");
        repository.upsertFeedback(user, "memory", memory, "saved", NOW);
        repository.upsertFeedback(user, "event", event, "dismissed", NOW);
        repository.upsertFeedback(id("user_other"), "memory", memory, "hidden", NOW);

        assertEquals(Map.of("memory|" + memory, "saved", "event|" + event, "dismissed"),
                repository.findActionsByUser(user));
        assertEquals(Map.of(), repository.findActionsByUser(id("nobody")));
    }

    @Test
    void concurrentFeedbackFromOneUserLeavesExactlyOneRow() throws Exception {
        String user = id("user_race");
        String target = id("memory_race");
        int threads = 8;
        CountDownLatch start = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        try {
            List<Future<?>> futures = new ArrayList<>();
            String[] actions = {"viewed", "saved", "hidden", "dismissed"};
            for (int i = 0; i < threads; i++) {
                String action = actions[i % actions.length];
                futures.add(pool.submit(() -> {
                    start.await();
                    repository.upsertFeedback(user, "memory", target, action, NOW);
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

        assertEquals(1, repository.findActionsByUser(user).size());
    }

    @Test
    void feedbackThroughTheServiceIsStoredInTheDatabase() {
        String user = id("user_svc");
        String target = id("memory_svc");

        var first = service.feedback(new FeedbackRequest(user, "memory", target, "viewed")).await().indefinitely();
        var second = service.feedback(new FeedbackRequest(user, "memory", target, "saved")).await().indefinitely();

        assertEquals("saved", second.action());
        assertEquals(first.createdAt(), second.createdAt());
        assertEquals(Map.of("memory|" + target, "saved"), jdbcRepository.findActionsByUser(user));
    }
}
