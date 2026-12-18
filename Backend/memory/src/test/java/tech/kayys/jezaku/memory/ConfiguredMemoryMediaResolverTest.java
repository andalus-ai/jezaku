package tech.kayys.jezaku.memory;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryCreateRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryResponse;

import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class ConfiguredMemoryMediaResolverTest {
    private static final MemoryMediaReference VIDEO = new MemoryMediaReference(
            "media_real", "owner",
            "https://cdn.jezaku.local/v.mp4", "https://cdn.jezaku.local/p.jpg",
            "active", "approved", "anchor_media", "video/mp4", 12_000L);

    @Test
    void seedMediaResolvesWithoutAskingTheMediaService() {
        List<String> asked = new ArrayList<>();
        ConfiguredMemoryMediaResolver resolver = new ConfiguredMemoryMediaResolver(
                new SeedMemoryMediaResolver(), id -> {
                    asked.add(id);
                    return null;
                });

        assertEquals("media_seed_courtyard", resolver.resolve("media_seed_courtyard").mediaId());
        assertTrue(asked.isEmpty());
    }

    @Test
    void otherIdsAreLookedUpInTheMediaService() {
        ConfiguredMemoryMediaResolver resolver = new ConfiguredMemoryMediaResolver(
                new SeedMemoryMediaResolver(), id -> "media_real".equals(id) ? VIDEO : null);

        assertEquals(VIDEO, resolver.resolve("media_real"));
        assertNull(resolver.resolve("media_unknown"));
    }

    @Test
    void aFrameCanBeCreatedFromRealMediaAndReportsItsKind() {
        MemoryService service = new MemoryService(
                new InMemoryMemoryRepository(),
                new ConfiguredMemoryMediaResolver(
                        new SeedMemoryMediaResolver(), id -> "media_real".equals(id) ? VIDEO : null),
                MemoryAudience.disabled(),
                MemoryOnSiteRule.off());

        MemoryResponse created = service.create(new MemoryCreateRequest(
                        "owner", "media_real", null, null, "frame",
                        new GeoPoint(-6.8801, 107.6111, 742.5),
                        5.0, 345.0, -12.5, 1.25, 3.2, "HYBRID", "public", null, null, null, null))
                .await().indefinitely();

        assertEquals("video/mp4", created.mediaContentType());
        assertEquals("https://cdn.jezaku.local/p.jpg", created.thumbnailUrl());
    }

    @Test
    void anotherOwnersMediaIsStillRefused() {
        MemoryService service = new MemoryService(
                new InMemoryMemoryRepository(),
                new ConfiguredMemoryMediaResolver(new SeedMemoryMediaResolver(), id -> VIDEO),
                MemoryAudience.disabled(),
                MemoryOnSiteRule.off());

        org.junit.jupiter.api.Assertions.assertThrows(jakarta.ws.rs.ForbiddenException.class, () -> service.create(
                        new MemoryCreateRequest(
                                "someone-else", "media_real", null, null, "frame",
                                new GeoPoint(-6.8801, 107.6111, 742.5),
                                5.0, 345.0, -12.5, 1.25, 3.2, "HYBRID", "private", null, null, null, null))
                .await().indefinitely());
    }
}
