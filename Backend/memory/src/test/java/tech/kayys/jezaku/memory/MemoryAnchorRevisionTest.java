package tech.kayys.jezaku.memory;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import jakarta.ws.rs.WebApplicationException;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchorUpdateRequest;

import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Proxy;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/** Anchor revisions stay unique and gap-free when refinements of one memory overlap. */
class MemoryAnchorRevisionTest {
    private static final Instant T0 = Instant.parse("2026-12-01T00:00:00Z");

    private static final MemorySpatialSafety PERMISSIVE = new MemorySpatialSafety() {
        @Override
        public void requirePublishPermitted(GeoPoint position) {
        }

        @Override
        public boolean isRenderPermitted(GeoPoint position) {
            return true;
        }

        @Override
        public List<String> evaluateDiscover(List<GeoPoint> positions) {
            return positions.stream().map(point -> "ALLOWED").toList();
        }
    };

    private static MemoryRecord memory(String id) {
        return new MemoryRecord(
                id, "owner_a", null, "external", "unverified", "https://cdn.jezaku.local/" + id + ".jpg", null, null,
                new GeoPoint(-6.88, 107.61, null), null, null, null, null, null, "geo", "public", List.of(), null,
                T0, T0, null);
    }

    private static MemoryService service(MemoryRepository repository) {
        return new MemoryService(
                repository, new SeedMemoryMediaResolver(), MemoryAudience.disabled(), MemoryOnSiteRule.off(),
                PERMISSIVE, false);
    }

    private static MemoryAnchorUpdateRequest refinement(double heading) {
        return new MemoryAnchorUpdateRequest(
                "owner_a", new GeoPoint(-6.89, 107.62, null), heading, null, null, null, 5.0, null, null, null);
    }

    private static List<Integer> revisions(MemoryRepository repository, String id) {
        return repository.anchorHistory(id).stream().map(MemoryAnchorHistoryRecord::revision).toList();
    }

    @Test
    void overlappingRefinementsGetDistinctConsecutiveRevisions() throws Exception {
        InMemoryMemoryRepository repository = new InMemoryMemoryRepository();
        repository.save(memory("memory_race"));
        MemoryService service = service(repository);
        // A request can lose at most once per rival, so fewer rivals than the service's attempts never conflict.
        int refinements = 8;
        ExecutorService pool = Executors.newFixedThreadPool(refinements);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<?>> calls = new ArrayList<>();
        for (int index = 0; index < refinements; index++) {
            double heading = index * 10.0;
            calls.add(pool.submit(() -> {
                start.await();
                return service.updateAnchor("memory_race", refinement(heading)).await().indefinitely();
            }));
        }
        start.countDown();
        for (Future<?> call : calls) {
            call.get(30, TimeUnit.SECONDS);
        }
        pool.shutdownNow();

        List<Integer> expected = new ArrayList<>();
        for (int revision = 1; revision <= refinements; revision++) {
            expected.add(revision);
        }
        assertEquals(expected, revisions(repository, "memory_race"));
    }

    @Test
    void aLostRaceTakesTheNextFreeRevision() {
        InMemoryMemoryRepository real = new InMemoryMemoryRepository();
        real.save(memory("memory_lost"));
        AtomicInteger refused = new AtomicInteger();
        MemoryRepository racing = (MemoryRepository) Proxy.newProxyInstance(
                MemoryRepository.class.getClassLoader(), new Class<?>[] {MemoryRepository.class},
                (proxy, method, args) -> {
                    try {
                        if (method.getName().equals("saveAnchorHistory")) {
                            // Another request takes revision 1 between our read and our write.
                            if (refused.getAndIncrement() == 0) {
                                MemoryAnchorHistoryRecord ours = (MemoryAnchorHistoryRecord) args[0];
                                real.saveAnchorHistory(new MemoryAnchorHistoryRecord(
                                        "rival_event", ours.memoryId(), ours.revision(), "owner_a", "refinement",
                                        ours.anchor(), ours.recordedAt()));
                            }
                        }
                        return method.invoke(real, args);
                    } catch (InvocationTargetException exception) {
                        throw exception.getCause();
                    }
                });

        service(racing).updateAnchor("memory_lost", refinement(45.0)).await().indefinitely();

        assertEquals(List.of(1, 2), revisions(real, "memory_lost"));
        assertEquals(2, refused.get());
    }

    @Test
    void reportsAConflictWhenTheRevisionStaysTaken() {
        InMemoryMemoryRepository real = new InMemoryMemoryRepository();
        real.save(memory("memory_busy"));
        MemoryRepository alwaysTaken = (MemoryRepository) Proxy.newProxyInstance(
                MemoryRepository.class.getClassLoader(), new Class<?>[] {MemoryRepository.class},
                (proxy, method, args) -> {
                    try {
                        return method.getName().equals("saveAnchorHistory") ? Boolean.FALSE : method.invoke(real, args);
                    } catch (InvocationTargetException exception) {
                        throw exception.getCause();
                    }
                });

        // Wrapped by Uni, so the failure surfaces from await().
        WebApplicationException conflict = assertThrows(WebApplicationException.class,
                () -> service(alwaysTaken).updateAnchor("memory_busy", refinement(10.0)).await().indefinitely());

        assertEquals(409, conflict.getResponse().getStatus());
    }
}
