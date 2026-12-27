package tech.kayys.jezaku.memory;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import jakarta.ws.rs.NotFoundException;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.geo.GeoBounds;
import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchor;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchorConfidence;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryCreateRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryResponse;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

/**
 * Exercises the PostgreSQL memory store, Flyway startup and the store selection against a real database.
 * Memories written through one service instance must be readable through another, which is what a restart
 * looks like to the data.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresMemoryTestResource.class, restrictToAnnotatedClass = true)
class JdbcMemoryRepositoryPostgresTest {
    @Inject
    MemoryRepository repository;

    @Inject
    JdbcMemoryRepository jdbcRepository;

    @Inject
    MemoryService service;

    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);

    private static MemoryRecord record(String id, String ownerId, Double altitude, List<String> tags) {
        return new MemoryRecord(
                id,
                ownerId,
                "media_" + id,
                "ready",
                "approved",
                "https://cdn.jezaku.local/memories/" + id + ".jpg",
                "https://cdn.jezaku.local/memories/" + id + "-thumb.jpg",
                "Caption for " + id,
                new GeoPoint(-6.8801, 107.6111, altitude),
                42.5,
                44.0,
                -3.0,
                0.5,
                4.0,
                "hybrid",
                "public",
                tags,
                "place_1",
                NOW.minusSeconds(60),
                NOW,
                "ornate",
                "video/mp4",
                12_000L,
                3.5,
                2.0);
    }

    private static MemoryAnchor anchor(int revision, double heading) {
        return new MemoryAnchor(
                "hybrid",
                "good",
                true,
                revision,
                "refinement",
                NOW,
                new GeoPoint(-6.8801, 107.6111, null),
                heading,
                heading,
                -3.0,
                0.5,
                4.0,
                new MemoryAnchorConfidence(82, "high", List.of("gps_good"), List.of("calibrate_compass")),
                3.5,
                2.0);
    }

    private static MemoryRecord feedMemory(String id, Instant capturedAt) {
        return new MemoryRecord(
                id, "owner_feed", null, "external", "unverified",
                "https://cdn.jezaku.local/" + id + ".jpg", null, null, new GeoPoint(-6.88, 107.61, null),
                null, null, null, null, null, "geo", "public", List.of(), null, capturedAt, NOW, null);
    }

    @Test
    void feedBatchesFollowTheFeedOrderAndTheKeysetWithoutGapsOrRepeats() {
        // Ids that a locale collation would order differently from String.compareTo: case, punctuation, prefixes.
        String prefix = "feedorder_" + UUID.randomUUID().toString().substring(0, 8) + "_";
        Instant base = Instant.parse("2031-01-01T00:00:00Z");
        List<MemoryRecord> stored = new java.util.ArrayList<>();
        for (String suffix : List.of("a", "B", "Z", "_", "a1", "A", "m", "M2")) {
            stored.add(feedMemory(prefix + suffix, base));
        }
        stored.add(feedMemory(prefix + "newer", base.plusSeconds(10)));
        stored.add(feedMemory(prefix + "older", base.minusSeconds(10)));
        stored.forEach(jdbcRepository::save);

        List<String> expected = stored.stream().map(MemoryRecord::id)
                .sorted(java.util.Comparator.<String, Instant>comparing(
                        id -> stored.stream().filter(m -> m.id().equals(id)).findFirst().get().capturedAt())
                        .reversed()
                        .thenComparing(java.util.Comparator.<String>reverseOrder()))
                .toList();

        // Walk the whole store in small batches; the memories of this test are one contiguous run of the feed.
        List<String> walked = new java.util.ArrayList<>();
        Instant afterAt = base.plusSeconds(11);
        String afterId = "~";
        for (int guard = 0; guard < 100; guard++) {
            List<MemoryRecord> batch = jdbcRepository.findFeedBatch(afterAt, afterId, 3);
            if (batch.isEmpty()) {
                break;
            }
            batch.stream().map(MemoryRecord::id).filter(id -> id.startsWith(prefix)).forEach(walked::add);
            MemoryRecord last = batch.get(batch.size() - 1);
            afterAt = last.capturedAt();
            afterId = last.id();
        }

        assertEquals(expected, walked);
    }

    @Test
    void feedBatchAgreesWithTheInProcessImplementation() {
        String prefix = "feedsame_" + UUID.randomUUID().toString().substring(0, 8) + "_";
        Instant base = Instant.parse("2032-01-01T00:00:00Z");
        for (int index = 0; index < 12; index++) {
            jdbcRepository.save(feedMemory(prefix + (char) ('a' + index % 4) + index, base.plusSeconds(index / 3)));
        }

        List<String> fromDatabase = jdbcRepository.findFeedBatch(null, null, 5).stream().map(MemoryRecord::id).toList();
        List<String> inProcess = MemoryFeedCursor.batch(jdbcRepository.findAll(), null, null, 5).stream()
                .map(MemoryRecord::id).toList();

        assertEquals(inProcess, fromDatabase);
        assertEquals(5, fromDatabase.size());
    }

    @Test
    void feedBatchLeavesOutMemoriesWithoutACaptureTime() {
        String id = "feednull_" + UUID.randomUUID();
        jdbcRepository.save(feedMemory(id, null));

        assertFalse(jdbcRepository.findFeedBatch(null, null, 1_000).stream().anyMatch(m -> m.id().equals(id)));
        assertNotNull(jdbcRepository.findById(id));
    }

    @Test
    void theStoreFollowsTheActiveDatasource() {
        // The injected bean is a client proxy; saving through it must reach PostgreSQL, not process memory.
        String id = "memory_selected_" + UUID.randomUUID();
        repository.save(record(id, "owner_a", 10.0, List.of("a")));

        assertNotNull(jdbcRepository.findById(id));
    }

    @Test
    void everyFieldRoundTripsIncludingTagsAndNulls() {
        String id = "memory_full_" + UUID.randomUUID();
        MemoryRecord full = record(id, "owner_a", 742.5, List.of("rooftop", "sunset"));
        jdbcRepository.save(full);

        assertEquals(full, jdbcRepository.findById(id));

        String sparseId = "memory_sparse_" + UUID.randomUUID();
        MemoryRecord sparse = new MemoryRecord(
                sparseId,
                "owner_a",
                null,
                "external",
                "unverified",
                "https://cdn.jezaku.local/memories/sparse.jpg",
                null,
                null,
                new GeoPoint(10.0, -20.0, null),
                null,
                null,
                null,
                null,
                null,
                "geo",
                "private",
                List.of(),
                null,
                null,
                NOW,
                null);
        jdbcRepository.save(sparse);

        MemoryRecord loaded = jdbcRepository.findById(sparseId);
        assertEquals(sparse, loaded);
        assertNull(loaded.position().altitudeMeters());
        assertNull(loaded.altitudeAccuracyMeters());
        assertNull(loaded.headingSpreadDegrees());
        assertNull(loaded.mediaDurationMillis());
        assertTrue(loaded.tags().isEmpty());
    }

    @Test
    void savingAgainReplacesTheRowAndAnUnknownIdIsNull() {
        String id = "memory_update_" + UUID.randomUUID();
        jdbcRepository.save(record(id, "owner_a", 10.0, List.of("one")));
        MemoryRecord changed = record(id, "owner_a", 11.0, List.of("two", "three"));
        jdbcRepository.save(changed);

        assertEquals(changed, jdbcRepository.findById(id));
        assertEquals(1, jdbcRepository.findAll().stream().filter(m -> m.id().equals(id)).count());
        assertNull(jdbcRepository.findById("memory_missing_" + UUID.randomUUID()));
    }

    @Test
    void areaOwnerAndMediaQueriesReturnTheSameRowsAsAFullScan() {
        String owner = "owner_query_" + UUID.randomUUID();
        // Unique, otherwise empty corners of the world so other tests' rows cannot interfere.
        MemoryRecord a = at("memory_q_a_" + UUID.randomUUID(), owner, -45.0, 170.0, "media_q_" + owner);
        MemoryRecord b = at("memory_q_b_" + UUID.randomUUID(), "other_" + owner, -45.0002, 170.0002, null);
        MemoryRecord far = at("memory_q_far_" + UUID.randomUUID(), owner, -44.0, 170.0, null);
        jdbcRepository.save(a);
        jdbcRepository.save(b);
        jdbcRepository.save(far);

        List<String> inArea = jdbcRepository.findWithin(GeoBounds.around(-45.0, 170.0, 500.0)).stream()
                .map(MemoryRecord::id).toList();
        assertEquals(java.util.Set.of(a.id(), b.id()), java.util.Set.copyOf(inArea));
        assertEquals(2, inArea.size());

        assertEquals(
                java.util.Set.of(a.id(), far.id()),
                jdbcRepository.findByOwner(owner).stream().map(MemoryRecord::id).collect(
                        java.util.stream.Collectors.toSet()));
        assertEquals(List.of(a.id()),
                jdbcRepository.findByMediaId("media_q_" + owner).stream().map(MemoryRecord::id).toList());
        assertTrue(jdbcRepository.findByOwner("nobody_" + UUID.randomUUID()).isEmpty());
        assertTrue(jdbcRepository.findByMediaId("media_none_" + UUID.randomUUID()).isEmpty());
        // The area query returns the full record, not just the id.
        assertEquals(a, jdbcRepository.findWithin(GeoBounds.around(-45.0, 170.0, 5.0)).getFirst());
    }

    @Test
    void anAreaOverTheAntimeridianIsQueriedAsTwoLongitudeRanges() {
        String owner = "owner_wrap_" + UUID.randomUUID();
        MemoryRecord east = at("memory_wrap_e_" + UUID.randomUUID(), owner, 1.0, 179.9995, null);
        MemoryRecord west = at("memory_wrap_w_" + UUID.randomUUID(), owner, 1.0, -179.9995, null);
        MemoryRecord elsewhere = at("memory_wrap_x_" + UUID.randomUUID(), owner, 1.0, 0.0, null);
        jdbcRepository.save(east);
        jdbcRepository.save(west);
        jdbcRepository.save(elsewhere);

        GeoBounds bounds = GeoBounds.around(1.0, 179.9995, 500.0);
        assertTrue(bounds.crossesAntimeridian());

        java.util.Set<String> ids = jdbcRepository.findWithin(bounds).stream()
                .map(MemoryRecord::id).collect(java.util.stream.Collectors.toSet());
        assertEquals(java.util.Set.of(east.id(), west.id()), ids);
    }

    private static MemoryRecord at(String id, String ownerId, double latitude, double longitude, String mediaId) {
        MemoryRecord base = record(id, ownerId, null, List.of());
        return new MemoryRecord(
                id, ownerId, mediaId, base.mediaStatus(), base.moderationStatus(), base.mediaUrl(),
                base.thumbnailUrl(), base.caption(), new GeoPoint(latitude, longitude, null),
                base.headingDegrees(), base.compassDegrees(), base.pitchDegrees(), base.rollDegrees(),
                base.gpsAccuracyMeters(), base.anchorType(), base.visibility(), base.tags(), base.placeId(),
                base.capturedAt(), base.createdAt(), base.frameStyle(), base.mediaContentType(),
                base.mediaDurationMillis(), base.altitudeAccuracyMeters(), base.headingSpreadDegrees());
    }

    @Test
    void anchorHistoryIsReturnedInRevisionOrderAndKeepsTheAnchor() {
        String id = "memory_history_" + UUID.randomUUID();
        jdbcRepository.save(record(id, "owner_a", 10.0, List.of()));
        jdbcRepository.saveAnchorHistory(new MemoryAnchorHistoryRecord(
                "event_b_" + id, id, 2, "owner_a", "refinement", anchor(2, 90.0), NOW.plusSeconds(2)));
        jdbcRepository.saveAnchorHistory(new MemoryAnchorHistoryRecord(
                "event_a_" + id, id, 1, "owner_a", "capture", anchor(1, 45.0), NOW.plusSeconds(1)));
        // The same event delivered twice is stored once.
        jdbcRepository.saveAnchorHistory(new MemoryAnchorHistoryRecord(
                "event_a_" + id, id, 1, "owner_a", "capture", anchor(1, 45.0), NOW.plusSeconds(1)));

        List<MemoryAnchorHistoryRecord> history = jdbcRepository.anchorHistory(id);

        assertEquals(2, history.size());
        assertEquals(1, history.get(0).revision());
        assertEquals(2, history.get(1).revision());
        assertEquals(anchor(1, 45.0), history.get(0).anchor());
        assertEquals(anchor(2, 90.0), history.get(1).anchor());
        assertEquals(3.5, history.get(1).anchor().altitudeAccuracyMeters());
        assertTrue(jdbcRepository.anchorHistory("memory_none_" + UUID.randomUUID()).isEmpty());
    }

    @Test
    void aRevisionThatIsAlreadyTakenIsRefusedAndNothingIsOverwritten() {
        String id = "memory_revision_" + UUID.randomUUID();
        jdbcRepository.save(record(id, "owner_a", 10.0, List.of()));
        MemoryAnchorHistoryRecord first = new MemoryAnchorHistoryRecord(
                "event_a_" + id, id, 1, "owner_a", "capture", anchor(1, 45.0), NOW.plusSeconds(1));

        assertTrue(jdbcRepository.saveAnchorHistory(first));
        // A concurrent refinement that computed the same revision loses instead of duplicating it.
        assertFalse(jdbcRepository.saveAnchorHistory(new MemoryAnchorHistoryRecord(
                "event_b_" + id, id, 1, "owner_a", "refinement", anchor(1, 90.0), NOW.plusSeconds(2))));
        // The same event delivered twice is refused too, and stored once.
        assertFalse(jdbcRepository.saveAnchorHistory(first));
        assertTrue(jdbcRepository.saveAnchorHistory(new MemoryAnchorHistoryRecord(
                "event_c_" + id, id, 2, "owner_a", "refinement", anchor(2, 90.0), NOW.plusSeconds(3))));

        List<MemoryAnchorHistoryRecord> history = jdbcRepository.anchorHistory(id);
        assertEquals(List.of(1, 2), history.stream().map(MemoryAnchorHistoryRecord::revision).toList());
        assertEquals(anchor(1, 45.0), history.get(0).anchor());
    }

    @Test
    void deletingAMemoryRemovesItsHistoryToo() {
        String id = "memory_delete_" + UUID.randomUUID();
        jdbcRepository.save(record(id, "owner_a", 10.0, List.of()));
        jdbcRepository.saveAnchorHistory(new MemoryAnchorHistoryRecord(
                "event_" + id, id, 1, "owner_a", "capture", anchor(1, 45.0), NOW));

        assertTrue(jdbcRepository.deleteById(id));
        assertNull(jdbcRepository.findById(id));
        assertTrue(jdbcRepository.anchorHistory(id).isEmpty());
        assertFalse(jdbcRepository.deleteById(id));
    }

    @Test
    void mediaSnapshotProgressIsUpsertedPerMediaId() {
        String mediaId = "media_progress_" + UUID.randomUUID();
        assertNull(jdbcRepository.findMediaSnapshotProgress(mediaId));

        jdbcRepository.saveMediaSnapshotProgress(new MemoryMediaSnapshotProgressRecord(mediaId, 3, NOW));
        jdbcRepository.saveMediaSnapshotProgress(
                new MemoryMediaSnapshotProgressRecord(mediaId, 7, NOW.plusSeconds(5)));

        MemoryMediaSnapshotProgressRecord progress = jdbcRepository.findMediaSnapshotProgress(mediaId);
        assertEquals(7, progress.lastSequence());
        assertEquals(NOW.plusSeconds(5), progress.updatedAt());
    }

    @Test
    void memoriesCreatedThroughTheServiceSurviveANewServiceInstance() {
        MemoryService first = newService();
        MemoryResponse created = first.create(new MemoryCreateRequest(
                        "owner_restart",
                        null,
                        "https://cdn.jezaku.local/upload/photo.jpg",
                        "https://cdn.jezaku.local/upload/photo-thumb.jpg",
                        "after restart",
                        new GeoPoint(-6.8801, 107.6111, 742.5),
                        5.0,
                        345.0,
                        -12.5,
                        1.25,
                        3.2,
                        "HYBRID",
                        "private",
                        null,
                        null,
                        null,
                        null,
                        4.5,
                        2.5))
                .await().indefinitely();

        MemoryService second = newService();
        MemoryResponse read = second.get(created.id(), -6.8801, 107.6111, "owner_restart")
                .await().indefinitely();

        assertEquals("after restart", read.caption());
        assertEquals(4.5, read.anchor().altitudeAccuracyMeters());
        assertEquals(2.5, read.anchor().headingSpreadDegrees());
        assertEquals("high", read.anchor().confidence().level());
        assertEquals(1, second.anchorHistory(created.id(), "owner_restart").await().indefinitely()
                .events().size());
    }

    @Test
    void demoDataIsNotWrittenIntoARealDatabaseByDefault() {
        // Using the CDI-managed service constructs it, and it decides about seeding from the datasource flag.
        assertThrows(NotFoundException.class,
                () -> service.get("memory_seed_courtyard", null, null, null).await().indefinitely());
        assertNull(jdbcRepository.findById("memory_seed_courtyard"));
    }

    private MemoryService newService() {
        return new MemoryService(
                repository,
                new SeedMemoryMediaResolver(),
                MemoryAudience.disabled(),
                MemoryOnSiteRule.off(),
                MemorySpatialSafety.allowAll(),
                false);
    }
}
