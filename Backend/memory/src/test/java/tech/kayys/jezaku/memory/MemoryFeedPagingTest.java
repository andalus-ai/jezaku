package tech.kayys.jezaku.memory;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import jakarta.ws.rs.BadRequestException;
import jakarta.ws.rs.WebApplicationException;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryResponse;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Base64;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import tech.kayys.jezaku.geo.GeoBounds;
import java.util.function.Predicate;

/** The global feed is read one page at a time; only a page of candidates goes to the spatial safety check. */
class MemoryFeedPagingTest {
    private static final Instant T0 = Instant.parse("2026-12-24T00:00:00Z");

    private static MemoryRecord memory(String id, Instant capturedAt) {
        return new MemoryRecord(
                id, "owner", null, "external", "unverified",
                "https://cdn.jezaku.local/" + id + ".jpg", "https://cdn.jezaku.local/" + id + "-thumb.jpg",
                "caption " + id, new GeoPoint(-6.88, 107.61, null),
                null, null, null, null, null, "geo", "public", List.of(), null, capturedAt, capturedAt, null);
    }

    /** Positions carry the memory index in the longitude so a test can tell which memory was evaluated. */
    private static MemoryRecord numbered(int index) {
        MemoryRecord base = memory(String.format("m%04d", index), T0.plusSeconds(index));
        return new MemoryRecord(
                base.id(), base.ownerId(), null, "external", "unverified", base.mediaUrl(), base.thumbnailUrl(),
                base.caption(), new GeoPoint(-6.88, 100.0 + index / 1000.0, null),
                null, null, null, null, null, "geo", "public", List.of(), null, base.capturedAt(), base.createdAt(),
                null);
    }

    private static final class RecordingSafety implements MemorySpatialSafety {
        final List<Integer> batchSizes = new ArrayList<>();
        final List<GeoPoint> evaluated = new ArrayList<>();
        private final Predicate<GeoPoint> denied;

        RecordingSafety(Predicate<GeoPoint> denied) {
            this.denied = denied;
        }

        @Override
        public void requirePublishPermitted(GeoPoint position) {
        }

        @Override
        public boolean isRenderPermitted(GeoPoint position) {
            return true;
        }

        @Override
        public List<String> evaluateDiscover(List<GeoPoint> positions) {
            batchSizes.add(positions.size());
            evaluated.addAll(positions);
            return positions.stream().map(point -> denied.test(point) ? "RESTRICTED" : "ALLOWED").toList();
        }
    }


    private static MemoryRecord numberedWithVisibility(int index, String visibility) {
        MemoryRecord base = numbered(index);
        return new MemoryRecord(
                base.id(), base.ownerId(), null, "external", "unverified", base.mediaUrl(), base.thumbnailUrl(),
                base.caption(), base.position(),
                null, null, null, null, null, "geo", visibility, List.of(), null, base.capturedAt(), base.createdAt(),
                null);
    }

    /** Delegates to a real store but records how the feed reads it, and refuses a read of everything. */
    private static final class CountingRepository implements MemoryRepository {
        final InMemoryMemoryRepository delegate = new InMemoryMemoryRepository();
        final List<Integer> feedLimits = new ArrayList<>();

        @Override public void save(MemoryRecord memory) { delegate.save(memory); }
        @Override public MemoryRecord findById(String id) { return delegate.findById(id); }
        @Override public List<MemoryRecord> findAll() { throw new AssertionError("the feed must not read every memory"); }
        @Override public List<MemoryRecord> findWithin(GeoBounds bounds) { return delegate.findWithin(bounds); }
        @Override public List<MemoryRecord> findFeedBatch(Instant afterCapturedAt, String afterId, int limit) {
            feedLimits.add(limit);
            return delegate.findFeedBatch(afterCapturedAt, afterId, limit);
        }
        @Override public List<MemoryRecord> findByOwner(String ownerId) { return delegate.findByOwner(ownerId); }
        @Override public List<MemoryRecord> findByMediaId(String mediaId) { return delegate.findByMediaId(mediaId); }
        @Override public boolean saveAnchorHistory(MemoryAnchorHistoryRecord event) { return delegate.saveAnchorHistory(event); }
        @Override public List<MemoryAnchorHistoryRecord> anchorHistory(String memoryId) { return delegate.anchorHistory(memoryId); }
        @Override public MemoryMediaSnapshotProgressRecord saveMediaSnapshotProgress(MemoryMediaSnapshotProgressRecord progress) {
            return delegate.saveMediaSnapshotProgress(progress);
        }
        @Override public MemoryMediaSnapshotProgressRecord findMediaSnapshotProgress(String mediaId) {
            return delegate.findMediaSnapshotProgress(mediaId);
        }
        @Override public boolean deleteById(String id) { return delegate.deleteById(id); }
    }

    private static MemoryService service(MemoryRepository repository, MemorySpatialSafety safety) {
        return new MemoryService(
                repository, new SeedMemoryMediaResolver(), MemoryAudience.disabled(), MemoryOnSiteRule.off(),
                safety, false);
    }

    private static InMemoryMemoryRepository repositoryOf(int count) {
        InMemoryMemoryRepository repository = new InMemoryMemoryRepository();
        for (int index = 0; index < count; index++) {
            repository.save(numbered(index));
        }
        return repository;
    }

    private static MemoryFeedPage page(MemoryService service, Integer limit, String cursor) {
        return service.feedPage(null, null, "visitor", limit, cursor).await().indefinitely();
    }

    private static List<String> ids(MemoryFeedPage page) {
        return page.items().stream().map(MemoryResponse::id).toList();
    }

    /** Follows cursors to the end and returns every id in the order served. */
    private static List<String> walk(MemoryService service, int limit) {
        List<String> all = new ArrayList<>();
        String cursor = null;
        for (int guard = 0; guard < 1_000; guard++) {
            MemoryFeedPage next = page(service, limit, cursor);
            all.addAll(ids(next));
            cursor = next.nextCursor();
            if (cursor == null) {
                return all;
            }
        }
        throw new AssertionError("paging did not terminate");
    }

    @Test
    void pagesCoverEveryMemoryNewestFirstWithoutGapsOrDuplicates() {
        RecordingSafety safety = new RecordingSafety(point -> false);
        MemoryService service = service(repositoryOf(130), safety);

        MemoryFeedPage first = page(service, 50, null);
        assertEquals(50, first.items().size());
        assertNotNull(first.nextCursor());
        assertEquals("m0129", first.items().get(0).id());

        MemoryFeedPage second = page(service, 50, first.nextCursor());
        MemoryFeedPage third = page(service, 50, second.nextCursor());
        assertEquals(50, second.items().size());
        assertEquals(30, third.items().size());
        assertNull(third.nextCursor());

        List<String> all = new ArrayList<>(ids(first));
        all.addAll(ids(second));
        all.addAll(ids(third));
        assertEquals(130, all.size());
        assertEquals(130, new HashSet<>(all).size());
        for (int index = 0; index < all.size(); index++) {
            assertEquals(String.format("m%04d", 129 - index), all.get(index));
        }
    }

    @Test
    void onlyOnePageOfCandidatesIsSentToTheSpatialSafetyCheck() {
        RecordingSafety safety = new RecordingSafety(point -> false);
        MemoryService service = service(repositoryOf(606), safety);

        MemoryFeedPage first = page(service, 50, null);

        assertEquals(50, first.items().size());
        assertEquals(List.of(50), safety.batchSizes);
    }

    @Test
    void feedNoLongerFailsClosedBecauseMoreThan500PublicMemoriesExist() {
        RecordingSafety safety = new RecordingSafety(point -> false);
        MemoryService service = service(repositoryOf(700), safety);

        assertEquals(700, walk(service, 100).size());
        assertTrue(safety.batchSizes.stream().allMatch(size -> size <= 100));
    }

    @Test
    void theThreeArgumentFeedIsTheFirstPageAtTheDefaultSize() {
        MemoryService service = service(repositoryOf(120), new RecordingSafety(point -> false));

        List<MemoryResponse> feed = service.feed(null, null, "visitor").await().indefinitely();

        assertEquals(50, feed.size());
        assertEquals("m0119", feed.get(0).id());
    }

    @Test
    void refusedCandidatesAreSkippedAndThePageIsToppedUp() {
        // Every odd-numbered memory sits in a restricted area.
        RecordingSafety safety = new RecordingSafety(point -> Math.round((point.longitude() - 100.0) * 1000) % 2 == 1);
        MemoryService service = service(repositoryOf(40), safety);

        MemoryFeedPage first = page(service, 10, null);

        assertEquals(10, first.items().size());
        assertTrue(ids(first).stream().allMatch(id -> Integer.parseInt(id.substring(1)) % 2 == 0));
        assertNotNull(first.nextCursor());
        List<String> all = walk(service, 10);
        assertEquals(20, all.size());
        assertTrue(all.stream().allMatch(id -> Integer.parseInt(id.substring(1)) % 2 == 0));
    }

    @Test
    void aPageStopsAfterAFewSafetyRoundsAndKeepsTheCursorMoving() {
        RecordingSafety safety = new RecordingSafety(point -> true);
        MemoryService service = service(repositoryOf(100), safety);

        MemoryFeedPage first = page(service, 10, null);

        // Everything is refused: five checks of ten, then the page is returned empty with a cursor to go on.
        assertTrue(first.items().isEmpty());
        assertEquals(List.of(10, 10, 10, 10, 10), safety.batchSizes);
        assertNotNull(first.nextCursor());
        assertTrue(walk(service, 10).isEmpty());
    }

    @Test
    void theFeedReadsOneBatchFromTheStoreNotEveryMemory() {
        CountingRepository store = new CountingRepository();
        for (int index = 0; index < 1_000; index++) {
            store.save(numbered(index));
        }
        MemoryService service = service(store, new RecordingSafety(point -> false));

        MemoryFeedPage first = page(service, 10, null);

        assertEquals(10, first.items().size());
        assertEquals("m0999", first.items().get(0).id());
        assertNotNull(first.nextCursor());
        // One batch of max(2 * limit, 50) rows plus the one that tells whether more follow.
        assertEquals(List.of(51), store.feedLimits);
    }

    @Test
    void hiddenMemoriesAreSkippedAcrossStoreBatchesUntilThePageIsFull() {
        CountingRepository store = new CountingRepository();
        for (int index = 0; index < 300; index++) {
            store.save(numberedWithVisibility(index, index >= 180 ? "private" : "public"));
        }
        MemoryService service = service(store, new RecordingSafety(point -> false));

        MemoryFeedPage first = page(service, 10, null);

        // The newest 120 are private: two full batches and part of a third are passed over.
        assertEquals(3, store.feedLimits.size());
        assertEquals("m0179", first.items().get(0).id());
        assertEquals(10, first.items().size());
        assertEquals(180, walk(service, 10).size());
    }

    @Test
    void aRequestStopsAfterAFewStoreReadsWhenEverythingNewIsHidden() {
        CountingRepository store = new CountingRepository();
        for (int index = 0; index < 1_000; index++) {
            store.save(numberedWithVisibility(index, index >= 20 ? "private" : "public"));
        }
        MemoryService service = service(store, new RecordingSafety(point -> false));

        MemoryFeedPage first = page(service, 10, null);

        assertTrue(first.items().isEmpty());
        assertEquals(10, store.feedLimits.size());
        assertNotNull(first.nextCursor());
        // Following the cursors still reaches the 20 visible memories at the end.
        assertEquals(20, walk(service, 10).size());
    }

    @Test
    void aFeedThatEndsExactlyOnAPageBoundaryHasNoCursor() {
        MemoryService service = service(repositoryOf(50), new RecordingSafety(point -> false));

        MemoryFeedPage only = page(service, 50, null);

        assertEquals(50, only.items().size());
        assertNull(only.nextCursor());
    }

    @Test
    void capturesAtTheSameInstantAreOrderedByIdAndNothingIsLostAtAPageBoundary() {
        InMemoryMemoryRepository repository = new InMemoryMemoryRepository();
        for (String id : List.of("a", "b", "c", "d", "e", "f", "g")) {
            repository.save(memory(id, T0));
        }
        MemoryService service = service(repository, new RecordingSafety(point -> false));

        assertEquals(List.of("g", "f", "e", "d", "c", "b", "a"), walk(service, 3));
    }

    @Test
    void aMemoryRemovedBetweenPagesDoesNotBreakTheNextPage() {
        InMemoryMemoryRepository repository = repositoryOf(10);
        MemoryService service = service(repository, new RecordingSafety(point -> false));

        MemoryFeedPage first = page(service, 4, null);
        assertEquals(List.of("m0009", "m0008", "m0007", "m0006"), ids(first));
        // The memory the cursor points at goes away, and a newer one arrives.
        repository.deleteById("m0006");
        repository.save(memory("m_new", T0.plusSeconds(500)));

        MemoryFeedPage second = page(service, 4, first.nextCursor());

        assertEquals(List.of("m0005", "m0004", "m0003", "m0002"), ids(second));
    }

    @Test
    void anEmptyFeedHasNoCursor() {
        MemoryService service = service(new InMemoryMemoryRepository(), new RecordingSafety(point -> false));

        MemoryFeedPage empty = page(service, null, null);

        assertTrue(empty.items().isEmpty());
        assertNull(empty.nextCursor());
    }

    @Test
    void anIncompleteSafetyAnswerStillFailsTheRequestClosed() {
        MemorySpatialSafety broken = new MemorySpatialSafety() {
            @Override
            public void requirePublishPermitted(GeoPoint position) {
            }

            @Override
            public boolean isRenderPermitted(GeoPoint position) {
                return true;
            }

            @Override
            public List<String> evaluateDiscover(List<GeoPoint> positions) {
                return List.of();
            }
        };
        MemoryService service = service(repositoryOf(5), broken);

        WebApplicationException failure = assertThrows(WebApplicationException.class, () -> page(service, 10, null));

        assertEquals(503, failure.getResponse().getStatus());
    }

    @Test
    void limitMustBeBetweenOneAndOneHundred() {
        MemoryService service = service(repositoryOf(3), new RecordingSafety(point -> false));

        assertThrows(BadRequestException.class, () -> page(service, 0, null));
        assertThrows(BadRequestException.class, () -> page(service, -5, null));
        assertThrows(BadRequestException.class, () -> page(service, 101, null));
        assertEquals(3, page(service, 100, null).items().size());
        assertEquals(1, page(service, 1, null).items().size());
    }

    @Test
    void aCursorThatThisServiceDidNotIssueIsRejected() {
        MemoryService service = service(repositoryOf(3), new RecordingSafety(point -> false));
        Base64.Encoder encoder = Base64.getUrlEncoder().withoutPadding();

        for (String bad : List.of(
                "not-a-cursor",
                "!!!",
                encoder.encodeToString("v2|2026-12-24T00:00:00Z|m1".getBytes(StandardCharsets.UTF_8)),
                encoder.encodeToString("v1|yesterday|m1".getBytes(StandardCharsets.UTF_8)),
                encoder.encodeToString("v1|2026-12-24T00:00:00Z|".getBytes(StandardCharsets.UTF_8)),
                encoder.encodeToString("v1|2026-12-24T00:00:00Z".getBytes(StandardCharsets.UTF_8)),
                "A".repeat(600))) {
            assertThrows(BadRequestException.class, () -> page(service, 10, bad), bad);
        }
        assertEquals(3, page(service, 10, "   ").items().size());
    }

    @Test
    void cursorsRoundTripAtFullInstantPrecisionAndKeepFeedOrder() {
        Instant precise = Instant.parse("2026-12-24T01:02:03.123456789Z");
        MemoryRecord record = memory("id|with|bars", precise);

        MemoryFeedCursor cursor = MemoryFeedCursor.parse(MemoryFeedCursor.of(record).encode());

        assertEquals(precise, cursor.capturedAt());
        assertEquals("id|with|bars", cursor.id());
        assertFalse(cursor.precedes(record));
        assertTrue(cursor.precedes(memory("a", precise.minusNanos(1))));
        assertFalse(cursor.precedes(memory("a", precise.plusNanos(1))));
        assertTrue(cursor.precedes(memory("a", precise)));
        assertFalse(cursor.precedes(memory("zzz", precise)));
        assertNull(MemoryFeedCursor.parse(null));
        Set<String> distinct = Set.of(
                MemoryFeedCursor.of(memory("x", T0)).encode(), MemoryFeedCursor.of(memory("y", T0)).encode());
        assertEquals(2, distinct.size());
    }
}
