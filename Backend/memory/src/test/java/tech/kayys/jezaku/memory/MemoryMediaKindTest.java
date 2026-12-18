package tech.kayys.jezaku.memory;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryCreateRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryResponse;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/** A frame's response says what kind of media it carries, so a client knows a recording from a photo. */
class MemoryMediaKindTest {
    private static MemoryService serviceResolving(MemoryMediaReference media) {
        return new MemoryService(
                new InMemoryMemoryRepository(),
                id -> media,
                MemoryAudience.disabled(),
                MemoryOnSiteRule.off());
    }

    private static MemoryResponse create(MemoryService service, String mediaId, String mediaUrl) {
        return create(service, mediaId, mediaUrl, "private");
    }

    private static MemoryResponse create(
            MemoryService service, String mediaId, String mediaUrl, String visibility) {
        return service.create(new MemoryCreateRequest(
                        "owner",
                        mediaId,
                        mediaUrl,
                        null,
                        "frame",
                        new GeoPoint(-6.8801, 107.6111, 742.5),
                        5.0, 345.0, -12.5, 1.25, 3.2,
                        "HYBRID",
                        visibility,
                        null, null, null, null))
                .await().indefinitely();
    }

    @Test
    void aRecordingReportsItsContentTypeAndLength() {
        MemoryService service = serviceResolving(new MemoryMediaReference(
                "media_video", "owner",
                "https://cdn.jezaku.local/video.mp4", "https://cdn.jezaku.local/poster.jpg",
                "active", "approved", "anchor_media", "video/mp4", 12_000L));

        MemoryResponse created = create(service, "media_video", null);

        assertEquals("video/mp4", created.mediaContentType());
        assertEquals(12_000L, created.mediaDurationMillis());
        assertEquals("https://cdn.jezaku.local/poster.jpg", created.thumbnailUrl());
        // Reading it back keeps the same answer.
        MemoryResponse read = service.get(created.id(), null, null, "owner").await().indefinitely();
        assertEquals("video/mp4", read.mediaContentType());
        assertEquals(12_000L, read.mediaDurationMillis());
    }

    @Test
    void nearbyDotsReportTheKindToo() {
        MemoryService service = serviceResolving(new MemoryMediaReference(
                "media_video", "owner",
                "https://cdn.jezaku.local/video.mp4", "https://cdn.jezaku.local/poster.jpg",
                "active", "approved", "anchor_media", "video/mp4", 12_000L));
        create(service, "media_video", null, "public");

        // Nearby lists what a stranger may see: public and approved.
        var dots = service.nearbyDots(-6.8801, 107.6111, 100.0, null, "stranger").await().indefinitely();

        assertEquals(1, dots.size());
        assertEquals("video/mp4", dots.get(0).mediaContentType());
        assertEquals(12_000L, dots.get(0).mediaDurationMillis());
        assertEquals("https://cdn.jezaku.local/poster.jpg", dots.get(0).thumbnailUrl());
    }

    @Test
    void aPhotoReportsItsContentTypeAndNoLength() {
        MemoryService service = serviceResolving(new MemoryMediaReference(
                "media_photo", "owner",
                "https://cdn.jezaku.local/photo.jpg", "https://cdn.jezaku.local/photo.jpg",
                "active", "approved", "memory_photo", "image/jpeg", null));

        MemoryResponse created = create(service, "media_photo", null);

        assertEquals("image/jpeg", created.mediaContentType());
        assertNull(created.mediaDurationMillis());
    }

    @Test
    void externalAndSeedMediaReportNothingRatherThanGuessing() {
        MemoryService external = serviceResolving(null);
        MemoryResponse created = create(external, null, "https://cdn.jezaku.local/legacy.jpg");

        assertNull(created.mediaContentType());
        assertNull(created.mediaDurationMillis());

        MemoryService seed = new MemoryService(
                new InMemoryMemoryRepository(),
                new SeedMemoryMediaResolver(),
                MemoryAudience.disabled(),
                MemoryOnSiteRule.off());
        MemoryResponse fromSeed = seed.create(new MemoryCreateRequest(
                        "user_current", "media_seed_courtyard", null, null, "frame",
                        new GeoPoint(-6.8801, 107.6111, 742.5),
                        5.0, 345.0, -12.5, 1.25, 3.2, "HYBRID", "private", null, null, null, null))
                .await().indefinitely();
        assertNull(fromSeed.mediaContentType());
    }

    @Test
    void editingTheFrameKeepsItsMediaKind() {
        MemoryService service = serviceResolving(new MemoryMediaReference(
                "media_video", "owner",
                "https://cdn.jezaku.local/video.mp4", "https://cdn.jezaku.local/poster.jpg",
                "active", "approved", "anchor_media", "video/mp4", 9_000L));
        MemoryResponse created = create(service, "media_video", null);

        MemoryResponse detailed = service.updateDetails(created.id(),
                        new MemoryDtos.MemoryDetailsUpdateRequest("owner", "new caption", "friends"))
                .await().indefinitely();

        assertEquals("video/mp4", detailed.mediaContentType());
        assertEquals(9_000L, detailed.mediaDurationMillis());
    }
}
