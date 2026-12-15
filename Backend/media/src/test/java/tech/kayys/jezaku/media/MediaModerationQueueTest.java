package tech.kayys.jezaku.media;

import jakarta.ws.rs.BadRequestException;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;

class MediaModerationQueueTest {
    private static final Instant T0 = Instant.parse("2026-12-15T00:00:00Z");

    @Test
    void statusDefaultsToPendingAndIsValidated() {
        assertEquals("pending", MediaModerationQueue.normalizeModerationStatus(null));
        assertEquals("pending", MediaModerationQueue.normalizeModerationStatus("  "));
        assertEquals("rejected", MediaModerationQueue.normalizeModerationStatus(" Rejected "));
        assertEquals("moderationStatus is not supported", assertThrows(
                BadRequestException.class,
                () -> MediaModerationQueue.normalizeModerationStatus("banned")).getMessage());
    }

    @Test
    void contentTypeAndPurposeFiltersAreOptionalAndValidated() {
        assertNull(MediaModerationQueue.normalizeContentType(null));
        assertNull(MediaModerationQueue.normalizeContentType(""));
        assertEquals("video/mp4", MediaModerationQueue.normalizeContentType(" VIDEO/MP4 "));
        assertThrows(BadRequestException.class, () -> MediaModerationQueue.normalizeContentType("video/avi"));

        assertNull(MediaModerationQueue.normalizePurpose(null));
        assertEquals("anchor_media", MediaModerationQueue.normalizePurpose("Anchor_Media"));
        assertThrows(BadRequestException.class, () -> MediaModerationQueue.normalizePurpose("ads"));
    }

    @Test
    void limitHasADefaultAndBounds() {
        assertEquals(50, MediaModerationQueue.normalizeLimit(null));
        assertEquals(1, MediaModerationQueue.normalizeLimit(1));
        assertEquals(100, MediaModerationQueue.normalizeLimit(100));
        assertEquals("limit must be between 1 and 100", assertThrows(
                BadRequestException.class, () -> MediaModerationQueue.normalizeLimit(0)).getMessage());
        assertThrows(BadRequestException.class, () -> MediaModerationQueue.normalizeLimit(101));
    }

    @Test
    void pendingItemsComeOldestFirstAndDeletedOnesNeverAppear() {
        List<MediaRecord> all = List.of(
                media("m3", "video/mp4", "anchor_media", "active", "pending", 3),
                media("m1", "image/jpeg", "memory_photo", "active", "pending", 1),
                media("m2", "video/mp4", "anchor_media", "deleted", "pending", 2),
                media("m4", "video/mp4", "anchor_media", "active", "approved", 4));

        List<MediaRecord> queue = MediaModerationQueue.select(all, "pending", null, null);

        assertEquals(List.of("m1", "m3"), ids(queue));
    }

    @Test
    void otherStatusesComeNewestFirst() {
        List<MediaRecord> all = List.of(
                media("a", "video/mp4", "anchor_media", "rejected", "rejected", 1),
                media("b", "video/mp4", "anchor_media", "rejected", "rejected", 5),
                media("c", "video/mp4", "anchor_media", "active", "pending", 3));

        assertEquals(List.of("b", "a"), ids(MediaModerationQueue.select(all, "rejected", null, null)));
    }

    @Test
    void filtersNarrowByContentTypeAndPurpose() {
        List<MediaRecord> all = List.of(
                media("v1", "video/mp4", "anchor_media", "active", "pending", 1),
                media("p1", "image/png", "anchor_media", "active", "pending", 2),
                media("v2", "video/mp4", "memory_photo", "active", "pending", 3));

        assertEquals(List.of("v1", "v2"), ids(MediaModerationQueue.select(all, "pending", "video/mp4", null)));
        assertEquals(List.of("v1"), ids(MediaModerationQueue.select(all, "pending", "video/mp4", "anchor_media")));
        assertEquals(List.of(), ids(MediaModerationQueue.select(all, "pending", "application/pdf", null)));
    }

    @Test
    void equalTimestampsKeepAStableOrderById() {
        List<MediaRecord> all = List.of(
                media("b", "video/mp4", "anchor_media", "active", "pending", 1),
                media("a", "video/mp4", "anchor_media", "active", "pending", 1));

        assertEquals(List.of("a", "b"), ids(MediaModerationQueue.select(all, "pending", null, null)));
    }

    private static List<String> ids(List<MediaRecord> records) {
        return records.stream().map(MediaRecord::mediaId).toList();
    }

    private static MediaRecord media(
            String id, String contentType, String purpose, String status, String moderation, long minutes) {
        Instant created = T0.plusSeconds(minutes * 60);
        return new MediaRecord(
                id, "owner_1", id + ".bin", contentType, 100L, "sha", purpose, List.of(),
                "objects/" + id, "https://cdn/" + id, status, moderation, created, created, null, null);
    }
}
