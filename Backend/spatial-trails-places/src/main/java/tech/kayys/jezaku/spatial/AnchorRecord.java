package tech.kayys.jezaku.spatial;

import tech.kayys.jezaku.spatial.SpatialDtos.GeoPoint;

import java.time.Instant;

record AnchorRecord(
        String id,
        String ownerId,
        String title,
        String mediaUrl,
        GeoPoint position,
        Double headingDegrees,
        String visibility,
        String placeId,
        Instant createdAt) {
}
