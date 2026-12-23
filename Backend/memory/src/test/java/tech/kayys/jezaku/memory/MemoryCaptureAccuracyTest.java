package tech.kayys.jezaku.memory;

import jakarta.ws.rs.WebApplicationException;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchorUpdateRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryCreateRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryResponse;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** The altitude accuracy and compass spread measured at capture are kept with the frame. */
class MemoryCaptureAccuracyTest {
    private static final GeoPoint HERE = new GeoPoint(-6.8801, 107.6111, 742.5);
    private static final GeoPoint ELSEWHERE = new GeoPoint(-6.8811, 107.6121, 745.0);

    private static MemoryService service() {
        return new MemoryService(
                new InMemoryMemoryRepository(),
                new SeedMemoryMediaResolver(),
                MemoryAudience.disabled(),
                MemoryOnSiteRule.off());
    }

    private static MemoryResponse create(MemoryService service, Double altitudeAccuracy, Double headingSpread) {
        return service.create(new MemoryCreateRequest(
                        "owner",
                        null,
                        "https://cdn.jezaku.local/upload/photo.jpg",
                        "https://cdn.jezaku.local/upload/photo-thumb.jpg",
                        "frame",
                        HERE,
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
                        altitudeAccuracy,
                        headingSpread))
                .await().indefinitely();
    }

    @Test
    void aNewFrameKeepsTheAltitudeAccuracyAndCompassSpread() {
        MemoryResponse created = create(service(), 4.5, 2.5);

        assertEquals(4.5, created.anchor().altitudeAccuracyMeters());
        assertEquals(2.5, created.anchor().headingSpreadDegrees());
    }

    @Test
    void aFrameWithoutThemLeavesThemUnknown() {
        MemoryResponse created = create(service(), null, null);

        assertNull(created.anchor().altitudeAccuracyMeters());
        assertNull(created.anchor().headingSpreadDegrees());
    }

    @Test
    void confidenceUsesTheMeasuredAltitudeAccuracyAndCompassSpread() {
        MemoryService service = service();

        var good = create(service, 4.5, 2.5).anchor();
        assertEquals("high", good.confidence().level());
        assertTrue(good.confidence().reasons().contains("altitude_accuracy_good"));

        var roughHeight = create(service, 40.0, 2.5).anchor();
        assertEquals("medium", roughHeight.confidence().level());
        assertTrue(roughHeight.confidence().reasons().contains("altitude_accuracy_poor"));
        assertTrue(roughHeight.confidence().recommendedActions().contains("recapture_for_better_altitude"));

        var swingingCompass = create(service, 4.5, 45.0).anchor();
        assertEquals("medium", swingingCompass.confidence().level());
        assertTrue(swingingCompass.confidence().reasons().contains("orientation_unreliable"));
    }

    @Test
    void theNewValuesDoNotChangeWhetherAFrameIsArReady() {
        MemoryService service = service();

        assertTrue(create(service, 4.5, 2.5).anchor().arReady());
        assertTrue(create(service, 40.0, 45.0).anchor().arReady());
        assertTrue(create(service, null, null).anchor().arReady());
    }

    @Test
    void aFrameFromAnOlderClientScoresAsBefore() {
        var anchor = create(service(), null, null).anchor();

        assertEquals("high", anchor.confidence().level());
        assertTrue(anchor.confidence().reasons().contains("altitude_present"));
    }

    @Test
    void anImpossibleAltitudeAccuracyIsRefused() {
        assertThrows(WebApplicationException.class, () -> create(service(), 0.0, null));
        assertThrows(WebApplicationException.class, () -> create(service(), -3.0, null));
        assertThrows(WebApplicationException.class, () -> create(service(), 20_000.0, null));
    }

    @Test
    void anImpossibleCompassSpreadIsRefused() {
        assertThrows(WebApplicationException.class, () -> create(service(), null, -1.0));
        assertThrows(WebApplicationException.class, () -> create(service(), null, 400.0));
    }

    @Test
    void aRefinementThatDoesNotMoveOrTurnKeepsThem() {
        MemoryService service = service();
        MemoryResponse created = create(service, 4.5, 2.5);

        MemoryResponse updated = service.updateAnchor(
                        created.id(),
                        new MemoryAnchorUpdateRequest("owner", null, null, null, -10.0, null, 2.8, null))
                .await().indefinitely();

        assertEquals(4.5, updated.anchor().altitudeAccuracyMeters());
        assertEquals(2.5, updated.anchor().headingSpreadDegrees());
    }

    @Test
    void aNewPositionOrHeadingDropsTheOldAccuracyUnlessItBringsItsOwn() {
        MemoryService service = service();
        MemoryResponse created = create(service, 4.5, 2.5);

        MemoryResponse moved = service.updateAnchor(
                        created.id(),
                        new MemoryAnchorUpdateRequest("owner", ELSEWHERE, 90.0, null, null, null, null, null))
                .await().indefinitely();

        assertNull(moved.anchor().altitudeAccuracyMeters());
        assertNull(moved.anchor().headingSpreadDegrees());

        MemoryResponse measured = service.updateAnchor(
                        created.id(),
                        new MemoryAnchorUpdateRequest("owner", ELSEWHERE, 90.0, null, null, null, null, null, 3.0, 1.5))
                .await().indefinitely();

        assertEquals(3.0, measured.anchor().altitudeAccuracyMeters());
        assertEquals(1.5, measured.anchor().headingSpreadDegrees());
    }
}
