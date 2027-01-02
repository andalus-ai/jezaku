package tech.kayys.jezaku.spatial;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import jakarta.ws.rs.BadRequestException;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.spatial.SpatialDtos.AnchorCreateRequest;
import tech.kayys.jezaku.spatial.SpatialDtos.AnchorResponse;
import tech.kayys.jezaku.spatial.SpatialDtos.GeoPoint;
import tech.kayys.jezaku.spatial.SpatialDtos.PlaceDetail;
import tech.kayys.jezaku.spatial.SpatialDtos.TrailCompletionRequest;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Anchor visibility and trail privacy, against the in-memory store. */
class SpatialVisibilityTest {
    private static final double LAT = -6.91755;
    private static final double LNG = 107.61905;

    private final SpatialService service = new SpatialService(SpatialSafety.allowAll());

    private String createAnchor(String owner, String visibility) {
        return service.createAnchor(new AnchorCreateRequest(owner, "Anchor " + visibility,
                "https://cdn.jezaku.local/a.jpg", new GeoPoint(LAT, LNG, 714.0), 10.0, visibility,
                "place_bandung_campus")).await().indefinitely().id();
    }

    private List<String> nearbyIds(String viewer) {
        return service.nearbyAnchors(LAT, LNG, 500, viewer).await().indefinitely().stream()
                .map(AnchorResponse::id).toList();
    }

    @Test
    void privateAndFriendsAnchorsAreVisibleOnlyToTheirOwner() {
        String owner = "owner_" + UUID.randomUUID();
        String stranger = "stranger_" + UUID.randomUUID();
        String publicId = createAnchor(owner, "public");
        String friendsId = createAnchor(owner, "friends");
        String privateId = createAnchor(owner, "private");

        assertTrue(nearbyIds(owner).containsAll(List.of(publicId, friendsId, privateId)));
        assertTrue(nearbyIds(stranger).contains(publicId));
        assertFalse(nearbyIds(stranger).contains(friendsId));
        assertFalse(nearbyIds(stranger).contains(privateId));
        // Anonymous callers are public-only, and the demo private anchor stays hidden too.
        assertTrue(nearbyIds(null).contains(publicId));
        assertFalse(nearbyIds(null).contains(privateId));
        assertFalse(nearbyIds(null).contains("anchor_private"));
        assertTrue(nearbyIds("family-user").contains("anchor_private"));
    }

    @Test
    void visibilityDefaultsToPrivateAndUnknownValuesAreRejected() {
        String owner = "owner_" + UUID.randomUUID();
        String id = service.createAnchor(new AnchorCreateRequest(owner, "Default", "", new GeoPoint(LAT, LNG, null),
                null, null, null)).await().indefinitely().id();

        assertFalse(nearbyIds(null).contains(id));
        assertTrue(nearbyIds(owner).contains(id));
        assertThrows(BadRequestException.class, () -> service.createAnchor(new AnchorCreateRequest(owner, "Bad", "",
                new GeoPoint(LAT, LNG, null), null, "everyone", null)).await().indefinitely());
    }

    @Test
    void oversizedFieldsAreRejectedBeforeStorage() {
        String owner = "owner_" + UUID.randomUUID();
        assertThrows(BadRequestException.class, () -> service.createAnchor(new AnchorCreateRequest(owner,
                "t".repeat(201), "", new GeoPoint(LAT, LNG, null), null, "public", null)).await().indefinitely());
        assertThrows(BadRequestException.class, () -> service.recordTrailCompletion(new TrailCompletionRequest(owner,
                "t", "camera", java.util.stream.IntStream.range(0, 201).mapToObj(i -> "stop_" + i).toList(),
                Instant.parse("2027-01-01T00:00:00Z"), Instant.parse("2027-01-01T00:10:00Z"), null))
                .await().indefinitely());
    }

    @Test
    void placeDetailShowsOnlyVisibleAnchorsAndOnlyTheViewersOwnTrails() {
        String owner = "owner_" + UUID.randomUUID();
        String other = "other_" + UUID.randomUUID();
        String publicId = createAnchor(owner, "public");
        String privateId = createAnchor(owner, "private");
        service.recordTrailCompletion(new TrailCompletionRequest(owner, "Mine", "camera",
                List.of(publicId, privateId), Instant.parse("2027-01-01T00:00:00Z"),
                Instant.parse("2027-01-01T00:10:00Z"), null)).await().indefinitely();
        service.recordTrailCompletion(new TrailCompletionRequest(other, "Theirs", "camera",
                List.of(publicId, "anchor_courtyard"), Instant.parse("2027-01-02T00:00:00Z"),
                Instant.parse("2027-01-02T00:10:00Z"), null)).await().indefinitely();

        PlaceDetail asOther = service.placeDetail("place_bandung_campus", other).await().indefinitely();
        PlaceDetail asOwner = service.placeDetail("place_bandung_campus", owner).await().indefinitely();
        PlaceDetail anonymous = service.placeDetail("place_bandung_campus", null).await().indefinitely();

        assertTrue(asOther.anchors().stream().anyMatch(anchor -> anchor.id().equals(publicId)));
        assertTrue(asOther.anchors().stream().noneMatch(anchor -> anchor.id().equals(privateId)));
        assertTrue(asOwner.anchors().stream().anyMatch(anchor -> anchor.id().equals(privateId)));
        // Each viewer sees their own trails only; anonymous callers see none.
        assertEquals(List.of("Theirs"), asOther.recentTrails().stream().map(trail -> trail.title()).toList());
        assertEquals(List.of("Mine"), asOwner.recentTrails().stream().map(trail -> trail.title()).toList());
        assertTrue(anonymous.recentTrails().isEmpty());
        // The private anchor is not counted for someone who cannot see it.
        assertEquals(asOwner.place().anchorCount() - 1, asOther.place().anchorCount());
    }

    @Test
    void searchBoxesCoverTheCircleAndWrapAtTheAntimeridian() {
        List<double[]> normal = SpatialService.searchBoxes(-6.9, 107.6, 1_000);
        assertEquals(1, normal.size());
        assertTrue(normal.get(0)[0] < -6.9 && normal.get(0)[1] > -6.9);
        assertTrue(normal.get(0)[2] < 107.6 && normal.get(0)[3] > 107.6);

        List<double[]> east = SpatialService.searchBoxes(0.0, 179.99, 5_000);
        assertEquals(2, east.size());
        assertEquals(180.0, east.get(0)[3]);
        assertEquals(-180.0, east.get(1)[2]);
        assertTrue(east.get(1)[3] < -179.9);

        List<double[]> west = SpatialService.searchBoxes(0.0, -179.99, 5_000);
        assertEquals(2, west.size());
        assertEquals(-180.0, west.get(1)[2]);
        assertTrue(west.get(0)[2] > 179.9);

        List<double[]> pole = SpatialService.searchBoxes(89.99, 10.0, 5_000);
        assertEquals(1, pole.size());
        assertEquals(-180.0, pole.get(0)[2]);
        assertEquals(180.0, pole.get(0)[3]);
        assertEquals(90.0, pole.get(0)[1]);
    }

    @Test
    void anchorsAcrossTheAntimeridianAreFound() {
        String owner = "owner_" + UUID.randomUUID();
        service.createAnchor(new AnchorCreateRequest(owner, "West of line", "", new GeoPoint(0.0, -179.9995, null),
                null, "public", null)).await().indefinitely();

        List<AnchorResponse> found = service.nearbyAnchors(0.0, 179.9995, 500, null).await().indefinitely();

        assertTrue(found.stream().anyMatch(anchor -> anchor.title().equals("West of line")));
    }
}
