package tech.kayys.jezaku.spatial;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.spatial.SpatialDtos.GeoPoint;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;

class InMemorySpatialRepositoryTest {
    private static final Instant T0 = Instant.parse("2027-01-01T00:00:00Z");

    private static TrailRecord trail(String id, String user, String source, Instant start, long seconds, String... stops) {
        return new TrailRecord(id, user, "T " + id, source, List.of(stops), start, start.plusSeconds(seconds), null);
    }

    @Test
    void statsPickFastestAndLatestAndCountSources() {
        InMemorySpatialRepository repository = new InMemorySpatialRepository();
        repository.saveTrail(trail("t1", "u", "camera", T0, 300, "a", "b"));
        repository.saveTrail(trail("t2", "u", "camera", T0.plusSeconds(1_000), 120, "a", "b", "c"));
        repository.saveTrail(trail("t3", "u", "nearby", T0.plusSeconds(2_000), 600, "a", "b"));
        repository.saveTrail(trail("t4", "other", "camera", T0, 5, "a", "b"));

        TrailStats stats = repository.trailStats("u");

        assertEquals(3, stats.completedTrailCount());
        assertEquals(7, stats.reachedStopCount());
        assertEquals(1_020, stats.totalElapsedSeconds());
        assertEquals("t2", stats.fastestTrailId());
        assertEquals("t3", stats.latestTrailId());
        assertEquals(Map.of("camera", 2, "nearby", 1), stats.sourceCounts());
        assertNull(repository.trailStats("nobody").fastestTrailId());
    }

    @Test
    void deletingATrailHistoryAlsoRemovesSavedMarks() {
        InMemorySpatialRepository repository = new InMemorySpatialRepository();
        repository.saveTrail(trail("t1", "u", "camera", T0, 60, "a", "b"));
        repository.saveTrailMark("u", "t1");

        assertEquals(Set.of("t1"), repository.findSavedTrailIds("u"));
        assertEquals(1, repository.deleteTrailsByUser("u"));
        assertTrue(repository.findSavedTrailIds("u").isEmpty());
        assertTrue(repository.findTrailsByUser("u", 10).isEmpty());
    }

    @Test
    void anchorQueriesApplyVisibilityAndTheBox() {
        InMemorySpatialRepository repository = new InMemorySpatialRepository();
        repository.saveAnchor(new AnchorRecord("a_pub", "o", "p", "", new GeoPoint(1, 1, null), null, "public", "pl", T0));
        repository.saveAnchor(new AnchorRecord("a_fr", "o", "f", "", new GeoPoint(1, 1, null), null, "friends", "pl", T0));
        repository.saveAnchor(new AnchorRecord("a_far", "o", "x", "", new GeoPoint(50, 50, null), null, "public", "pl", T0));

        assertEquals(List.of("a_pub"), repository.findVisibleAnchorsInBox(null, 0, 2, 0, 2).stream().map(AnchorRecord::id).toList());
        assertEquals(List.of("a_fr", "a_pub"), repository.findVisibleAnchorsInBox("o", 0, 2, 0, 2).stream().map(AnchorRecord::id).toList());
        assertEquals(List.of("a_far", "a_pub"), repository.findVisibleAnchorsByPlaces(null, Set.of("pl")).stream().map(AnchorRecord::id).toList());
        assertTrue(repository.findVisibleAnchorsByPlaces("o", Set.of()).isEmpty());
    }
}
