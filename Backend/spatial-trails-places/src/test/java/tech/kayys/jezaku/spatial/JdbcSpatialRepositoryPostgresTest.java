package tech.kayys.jezaku.spatial;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.spatial.SpatialDtos.AnchorCreateRequest;
import tech.kayys.jezaku.spatial.SpatialDtos.GeoPoint;
import tech.kayys.jezaku.spatial.SpatialDtos.TrailCompletionRequest;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

/**
 * Exercises the PostgreSQL spatial store, its Flyway migration and the store selection against a real database:
 * visibility-scoped anchor queries, trail statistics, saved marks and cascade, and concurrent writers.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresSpatialTestResource.class, restrictToAnnotatedClass = true)
class JdbcSpatialRepositoryPostgresTest {
    // Postgres stores microseconds; whole seconds keep equality exact.
    private static final Instant T0 = Instant.now().truncatedTo(ChronoUnit.SECONDS);

    @Inject
    SpatialRepository repository;

    @Inject
    JdbcSpatialRepository jdbcRepository;

    @Inject
    SpatialService service;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private static AnchorRecord anchor(String owner, String visibility, double lat, double lng, String placeId) {
        return new AnchorRecord(id("anchor"), owner, "Title", "https://cdn.jezaku.local/a.jpg",
                new GeoPoint(lat, lng, 12.5), 90.0, visibility, placeId, T0);
    }

    private static TrailRecord trail(String user, String source, Instant start, long seconds, String... stops) {
        return new TrailRecord(id("trail"), user, "Trail", source, List.of(stops), start, start.plusSeconds(seconds),
                "wall_1");
    }

    @Test
    void storeIsTheDatabaseStoreAndNoDemoDataIsServed() {
        AnchorRecord probe = anchor(id("owner"), "public", 10.0, 10.0, null);
        repository.saveAnchor(probe);
        // A row written through the injected proxy must be visible to the JDBC store.
        assertEquals(List.of(probe), jdbcRepository.findVisibleAnchorsInBox(null, 9.9, 10.1, 9.9, 10.1));

        // The demo anchors and places are not loaded when a database is in use.
        assertTrue(service.nearbyAnchors(-6.91755, 107.61905, 500, null).await().indefinitely().isEmpty());
        assertTrue(service.nearbyPlaces(-6.91755, 107.61905, 500).await().indefinitely().isEmpty());
    }

    @Test
    void anchorsRoundTripWithOptionalAltitudeHeadingAndPlace() {
        String owner = id("owner");
        AnchorRecord full = anchor(owner, "public", 20.0, 20.0, "place_x");
        AnchorRecord bare = new AnchorRecord(id("anchor"), owner, "Bare", "", new GeoPoint(20.0001, 20.0001, null), null,
                "public", null, T0);
        repository.saveAnchor(full);
        repository.saveAnchor(bare);

        List<AnchorRecord> found = repository.findVisibleAnchorsInBox(null, 19.99, 20.01, 19.99, 20.01);

        assertTrue(found.contains(full));
        assertTrue(found.contains(bare));
    }

    @Test
    void visibilityIsEnforcedByTheQueries() {
        String owner = id("owner");
        String stranger = id("stranger");
        AnchorRecord pub = anchor(owner, "public", 30.0, 30.0, "place_v");
        AnchorRecord friends = anchor(owner, "friends", 30.0, 30.0, "place_v");
        AnchorRecord priv = anchor(owner, "private", 30.0, 30.0, "place_v");
        for (AnchorRecord record : List.of(pub, friends, priv)) {
            repository.saveAnchor(record);
        }

        List<String> asOwner = ids(repository.findVisibleAnchorsInBox(owner, 29.9, 30.1, 29.9, 30.1));
        List<String> asStranger = ids(repository.findVisibleAnchorsInBox(stranger, 29.9, 30.1, 29.9, 30.1));
        List<String> anonymous = ids(repository.findVisibleAnchorsInBox(null, 29.9, 30.1, 29.9, 30.1));

        assertEquals(Set.of(pub.id(), friends.id(), priv.id()), Set.copyOf(asOwner));
        assertEquals(List.of(pub.id()), asStranger);
        assertEquals(List.of(pub.id()), anonymous);
        assertEquals(List.of(pub.id()), ids(repository.findVisibleAnchorsByPlaces(stranger, Set.of("place_v"))));
        assertEquals(3, repository.findVisibleAnchorsByPlaces(owner, Set.of("place_v")).size());
        assertTrue(repository.findVisibleAnchorsByPlaces(owner, Set.of()).isEmpty());
        assertTrue(repository.findVisibleAnchorsInBox(owner, 0, 1, 0, 1).isEmpty());
    }

    @Test
    void boxQueryThroughTheServiceRespectsDistanceAndVisibility() {
        String owner = id("owner");
        service.createAnchor(new AnchorCreateRequest(owner, "Near", "", new GeoPoint(40.0, 40.0, null), null, "public",
                null)).await().indefinitely();
        service.createAnchor(new AnchorCreateRequest(owner, "Hidden", "", new GeoPoint(40.0, 40.0001, null), null,
                "private", null)).await().indefinitely();
        // Inside the search box corner but outside the circle.
        service.createAnchor(new AnchorCreateRequest(owner, "Corner", "", new GeoPoint(40.0089, 40.0117, null), null,
                "public", null)).await().indefinitely();

        var anonymous = service.nearbyAnchors(40.0, 40.0, 1_000, null).await().indefinitely();
        var asOwner = service.nearbyAnchors(40.0, 40.0, 1_000, owner).await().indefinitely();

        assertEquals(List.of("Near"), anonymous.stream().map(a -> a.title()).toList());
        assertEquals(Set.of("Near", "Hidden"), asOwner.stream().map(a -> a.title()).collect(java.util.stream.Collectors.toSet()));
    }

    @Test
    void trailsRoundTripAndAreListedNewestFirstPerUser() {
        String user = id("user");
        TrailRecord older = trail(user, "camera", T0, 300, "a", "b");
        TrailRecord newer = trail(user, "nearby", T0.plusSeconds(1_000), 120, "a", "b", "c");
        TrailRecord foreign = trail(id("other"), "camera", T0, 10, "a", "b");
        for (TrailRecord record : List.of(older, newer, foreign)) {
            repository.saveTrail(record);
        }

        assertEquals(newer, repository.findTrail(newer.id()));
        assertEquals(List.of(newer, older), repository.findTrailsByUser(user, 10));
        assertEquals(List.of(newer), repository.findTrailsByUser(user, 1));
        assertNull(repository.findTrail(id("trail_missing")));
    }

    @Test
    void statsMatchTheInMemoryRules() {
        String user = id("user");
        repository.saveTrail(trail(user, "camera", T0, 300, "a", "b"));
        TrailRecord fastest = trail(user, "camera", T0.plusSeconds(1_000), 120, "a", "b", "c");
        repository.saveTrail(fastest);
        TrailRecord latest = trail(user, "nearby", T0.plusSeconds(2_000), 600, "a", "b");
        repository.saveTrail(latest);

        TrailStats stats = repository.trailStats(user);

        assertEquals(3, stats.completedTrailCount());
        assertEquals(7, stats.reachedStopCount());
        assertEquals(1_020, stats.totalElapsedSeconds());
        assertEquals(fastest.id(), stats.fastestTrailId());
        assertEquals(latest.id(), stats.latestTrailId());
        assertEquals(Map.of("camera", 2, "nearby", 1), stats.sourceCounts());

        TrailStats empty = repository.trailStats(id("nobody"));
        assertEquals(0, empty.completedTrailCount());
        assertNull(empty.fastestTrailId());
        assertNull(empty.latestTrailId());
        assertTrue(empty.sourceCounts().isEmpty());
    }

    @Test
    void savedMarksAreIdempotentListedNewestFirstAndRemovedWithTheHistory() {
        String user = id("user");
        TrailRecord first = trail(user, "camera", T0, 60, "a", "b");
        TrailRecord second = trail(user, "camera", T0.plusSeconds(500), 60, "a", "b");
        repository.saveTrail(first);
        repository.saveTrail(second);

        repository.saveTrailMark(user, first.id());
        repository.saveTrailMark(user, first.id());
        repository.saveTrailMark(user, second.id());

        assertEquals(Set.of(first.id(), second.id()), repository.findSavedTrailIds(user));
        assertEquals(List.of(second, first), repository.findSavedTrails(user));
        repository.removeTrailMark(user, second.id());
        assertEquals(List.of(first), repository.findSavedTrails(user));

        assertEquals(2, repository.deleteTrailsByUser(user));
        assertTrue(repository.findSavedTrailIds(user).isEmpty());
        assertTrue(repository.findTrailsByUser(user, 10).isEmpty());
        assertEquals(0, repository.deleteTrailsByUser(user));
    }

    @Test
    void trailsTouchingStopsAreScopedToTheUserAndCountedAcrossUsers() {
        String user = id("user");
        String other = id("other");
        String stop = id("stop");
        TrailRecord mine = trail(user, "camera", T0, 60, stop, "x");
        TrailRecord theirs = trail(other, "camera", T0.plusSeconds(10), 60, stop, "y");
        TrailRecord unrelated = trail(user, "camera", T0.plusSeconds(20), 60, "p", "q");
        for (TrailRecord record : List.of(mine, theirs, unrelated)) {
            repository.saveTrail(record);
        }

        assertEquals(List.of(mine), repository.findUserTrailsTouching(user, Set.of(stop), 10));
        assertEquals(2, repository.countTrailsTouching(Set.of(stop)));
        assertEquals(0, repository.countTrailsTouching(Set.of()));
        assertTrue(repository.findUserTrailsTouching(user, Set.of(), 10).isEmpty());
    }

    @Test
    void serviceTrailFlowWorksAgainstTheDatabase() {
        String user = id("user");
        var entry = service.recordTrailCompletion(new TrailCompletionRequest(user, "Flow", "Virtual Wall",
                List.of("s1", "s2", "s2"), Instant.parse("2027-01-01T00:00:00Z"),
                Instant.parse("2027-01-01T00:08:00Z"), "wall_9")).await().indefinitely();

        assertEquals(2, entry.stopCount());
        assertEquals(480, entry.elapsedSeconds());
        assertEquals("virtual_wall", entry.source());
        var saved = service.saveTrail(user, entry.id()).await().indefinitely();
        assertTrue(saved.saved());
        var history = service.trailHistory(user).await().indefinitely();
        assertEquals(1, history.summary().completedTrailCount());
        assertEquals(entry.id(), history.summary().fastestTrailId());
        assertTrue(history.trails().get(0).saved());
        assertEquals(1, service.savedTrails(user).await().indefinitely().size());

        var cleared = service.clearTrailHistory(user).await().indefinitely();
        assertEquals(0, cleared.summary().completedTrailCount());
        assertTrue(service.savedTrails(user).await().indefinitely().isEmpty());
    }

    @Test
    void concurrentMarksAndSavesDoNotFail() throws Exception {
        String user = id("user");
        TrailRecord record = trail(user, "camera", T0, 60, "a", "b");
        repository.saveTrail(record);
        int threads = 8;
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<?>> futures = new ArrayList<>();
        for (int i = 0; i < threads; i++) {
            futures.add(pool.submit(() -> {
                start.await();
                repository.saveTrailMark(user, record.id());
                repository.saveTrail(record);
                return null;
            }));
        }
        start.countDown();
        for (Future<?> future : futures) {
            future.get();
        }
        pool.shutdown();

        assertEquals(Set.of(record.id()), repository.findSavedTrailIds(user));
        assertEquals(1, repository.findTrailsByUser(user, 10).size());
    }

    private static List<String> ids(List<AnchorRecord> records) {
        return records.stream().map(AnchorRecord::id).toList();
    }
}
