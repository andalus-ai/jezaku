package tech.kayys.jezaku.memory;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.geo.GeoBounds;
import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;
import tech.kayys.jezaku.memory.MemoryDtos.MiniMapDot;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapDot;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * The nearby and minimap listings read only the area around the caller, and only those positions are sent to
 * the spatial safety check. The result must be the same as scanning every memory.
 */
class MemoryBoundingBoxQueryTest {
    private static final double LAT = -6.8801;
    private static final double LNG = 107.6111;
    // One degree of latitude is about 111.19 km.
    private static final double METERS_PER_DEGREE = 111_195.0;
    private static final Instant NOW = Instant.parse("2026-12-24T00:00:00Z");

    private static MemoryRecord at(String id, String owner, double latitude, double longitude) {
        return new MemoryRecord(
                id, owner, null, "external", "unverified",
                "https://cdn.jezaku.local/" + id + ".jpg", "https://cdn.jezaku.local/" + id + "-thumb.jpg",
                "caption " + id, new GeoPoint(latitude, longitude, null),
                null, null, null, null, null, "geo", "public", List.of(), null, NOW, NOW, null);
    }

    private static MemoryRecord withMedia(String id, String owner, double latitude, double longitude, String mediaId) {
        MemoryRecord base = at(id, owner, latitude, longitude);
        return new MemoryRecord(
                id, owner, mediaId, "active", "approved", base.mediaUrl(), base.thumbnailUrl(), base.caption(),
                base.position(), null, null, null, null, null, "geo", "public", List.of(), null, NOW, NOW, null);
    }

    private static final class RecordingSafety implements MemorySpatialSafety {
        final List<GeoPoint> evaluated = new ArrayList<>();

        @Override
        public void requirePublishPermitted(GeoPoint position) {
        }

        @Override
        public boolean isRenderPermitted(GeoPoint position) {
            return true;
        }

        @Override
        public List<String> evaluateDiscover(List<GeoPoint> positions) {
            evaluated.addAll(positions);
            return positions.stream().map(ignored -> "ALLOWED").toList();
        }
    }

    private static MemoryService service(InMemoryMemoryRepository repository, RecordingSafety safety) {
        return new MemoryService(
                repository, new SeedMemoryMediaResolver(), MemoryAudience.disabled(), MemoryOnSiteRule.off(),
                safety, false);
    }

    private static InMemoryMemoryRepository repositoryWithFarMemories() {
        InMemoryMemoryRepository repository = new InMemoryMemoryRepository();
        repository.save(at("near_centre", "a", LAT, LNG));
        repository.save(at("near_inside_edge", "b", LAT + 480.0 / METERS_PER_DEGREE, LNG));
        // North of the box and of the radius: never read.
        repository.save(at("outside_box", "c", LAT + 520.0 / METERS_PER_DEGREE, LNG));
        // Inside the box but about 636 m away: read and sent to safety, then cut by the exact distance.
        repository.save(at("corner_outside_radius", "f", LAT + 450.0 / METERS_PER_DEGREE,
                LNG + 450.0 / (METERS_PER_DEGREE * Math.cos(Math.toRadians(LAT)))));
        repository.save(at("far_5km", "d", LAT + 5_000.0 / METERS_PER_DEGREE, LNG));
        repository.save(at("far_other_side_of_the_world", "e", 40.0, -72.0));
        // More than the safety service accepts in one batch (500): scanning everything would fail closed.
        for (int i = 0; i < 600; i++) {
            repository.save(at("crowd_" + i, "crowd", 35.0 + i * 0.001, 139.0));
        }
        return repository;
    }

    @Test
    void nearbyReturnsTheSameDotsAsAFullScanAndSendsOnlyTheAreaToSafety() {
        RecordingSafety safety = new RecordingSafety();
        MemoryService service = service(repositoryWithFarMemories(), safety);

        List<MiniMapDot> dots = service.nearbyDots(LAT, LNG, 500.0, null).await().indefinitely();

        assertEquals(
                List.of("near_centre", "near_inside_edge"),
                dots.stream().map(MiniMapDot::id).toList());
        // Only the area is read: the corner memory is in the box, so it reaches safety and is then cut by distance.
        Set<GeoPoint> expected = Set.of(
                new GeoPoint(LAT, LNG, null),
                new GeoPoint(LAT + 480.0 / METERS_PER_DEGREE, LNG, null),
                new GeoPoint(LAT + 450.0 / METERS_PER_DEGREE,
                        LNG + 450.0 / (METERS_PER_DEGREE * Math.cos(Math.toRadians(LAT))), null));
        assertEquals(expected, Set.copyOf(safety.evaluated));
        assertEquals(3, safety.evaluated.size(), "far memories must not reach the safety check");
    }

    @Test
    void minimapUsesTheSameBox() {
        RecordingSafety safety = new RecordingSafety();
        MemoryService service = service(repositoryWithFarMemories(), safety);

        var response = service.minimap(LAT, LNG, null, null, null, 500.0, null, null, null)
                .await().indefinitely();

        assertEquals(
                List.of("near_centre", "near_inside_edge"),
                response.dots().stream().map(MemoryMinimapDot::id).toList());
        assertEquals(2, response.totalAvailableCount());
        assertEquals(3, safety.evaluated.size());
    }

    @Test
    void aCircleOverTheAntimeridianFindsMemoriesOnBothSides() {
        InMemoryMemoryRepository repository = new InMemoryMemoryRepository();
        repository.save(at("east_side", "a", 0.0, 179.9995));
        repository.save(at("west_side", "b", 0.0, -179.9995));
        repository.save(at("prime_meridian", "c", 0.0, 0.0));
        MemoryService service = service(repository, new RecordingSafety());

        List<String> fromEast = service.nearbyDots(0.0, 179.9995, 500.0, null).await().indefinitely().stream()
                .map(MiniMapDot::id).toList();
        List<String> fromWest = service.nearbyDots(0.0, -179.9995, 500.0, null).await().indefinitely().stream()
                .map(MiniMapDot::id).toList();

        assertEquals(Set.of("east_side", "west_side"), Set.copyOf(fromEast));
        assertEquals(Set.of("east_side", "west_side"), Set.copyOf(fromWest));
    }

    @Test
    void aPoleCentredCircleStillFindsMemoriesAtEveryLongitude() {
        InMemoryMemoryRepository repository = new InMemoryMemoryRepository();
        repository.save(at("pole_a", "a", 89.9995, 10.0));
        repository.save(at("pole_b", "b", 89.9995, -170.0));
        MemoryService service = service(repository, new RecordingSafety());

        List<String> ids = service.nearbyDots(89.9999, 0.0, 500.0, null).await().indefinitely().stream()
                .map(MiniMapDot::id).toList();

        assertEquals(Set.of("pole_a", "pole_b"), Set.copyOf(ids));
    }

    @Test
    void theGlobalFeedHasNoAreaAndPagesThroughEveryPublicMemory() {
        InMemoryMemoryRepository repository = repositoryWithFarMemories();
        RecordingSafety safety = new RecordingSafety();
        MemoryService service = service(repository, safety);

        // 606 public memories, wherever they are; the feed has no area, so it is read page by page.
        int total = 0;
        String cursor = null;
        do {
            MemoryFeedPage page = service.feedPage(null, null, "visitor", 100, cursor).await().indefinitely();
            total += page.items().size();
            cursor = page.nextCursor();
        } while (cursor != null);

        assertEquals(606, total);
        assertEquals(606, safety.evaluated.size());
    }

    @Test
    void repositoryQueriesNarrowByAreaOwnerAndMedia() {
        InMemoryMemoryRepository repository = new InMemoryMemoryRepository();
        repository.save(at("one", "owner_1", 10.0, 20.0));
        repository.save(at("two", "owner_2", 10.0005, 20.0005));
        repository.save(at("three", "owner_1", 50.0, 60.0));
        repository.save(withMedia("four", "owner_1", 10.0, 20.0, "media_4"));

        assertEquals(
                Set.of("one", "two", "four"),
                repository.findWithin(GeoBounds.around(10.0, 20.0, 500.0)).stream()
                        .map(MemoryRecord::id).collect(Collectors.toSet()));
        assertEquals(
                Set.of("one", "three", "four"),
                repository.findByOwner("owner_1").stream().map(MemoryRecord::id).collect(Collectors.toSet()));
        assertTrue(repository.findByOwner("nobody").isEmpty());
        assertEquals(List.of("four"), repository.findByMediaId("media_4").stream().map(MemoryRecord::id).toList());
        assertTrue(repository.findByMediaId("media_missing").isEmpty());
        assertFalse(repository.findWithin(GeoBounds.world()).isEmpty());
    }
}
