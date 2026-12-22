package tech.kayys.jezaku.memory;

import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;

import java.time.Instant;
import java.util.List;

record MemoryRecord(
        String id,
        String ownerId,
        String mediaId,
        String mediaStatus,
        String moderationStatus,
        String mediaUrl,
        String thumbnailUrl,
        String caption,
        GeoPoint position,
        Double headingDegrees,
        Double compassDegrees,
        Double pitchDegrees,
        Double rollDegrees,
        Double gpsAccuracyMeters,
        String anchorType,
        String visibility,
        List<String> tags,
        String placeId,
        Instant capturedAt,
        Instant createdAt,
        String frameStyle,
        String mediaContentType,
        Long mediaDurationMillis,
        Double altitudeAccuracyMeters,
        Double headingSpreadDegrees) {
    /** A record whose altitude accuracy and compass spread are not known. */
    MemoryRecord(
            String id,
            String ownerId,
            String mediaId,
            String mediaStatus,
            String moderationStatus,
            String mediaUrl,
            String thumbnailUrl,
            String caption,
            GeoPoint position,
            Double headingDegrees,
            Double compassDegrees,
            Double pitchDegrees,
            Double rollDegrees,
            Double gpsAccuracyMeters,
            String anchorType,
            String visibility,
            List<String> tags,
            String placeId,
            Instant capturedAt,
            Instant createdAt,
            String frameStyle,
            String mediaContentType,
            Long mediaDurationMillis) {
        this(id, ownerId, mediaId, mediaStatus, moderationStatus, mediaUrl, thumbnailUrl, caption, position,
                headingDegrees, compassDegrees, pitchDegrees, rollDegrees, gpsAccuracyMeters, anchorType,
                visibility, tags, placeId, capturedAt, createdAt, frameStyle, mediaContentType,
                mediaDurationMillis, null, null);
    }

    /** A record whose media content type and length are not known (photos, external links). */
    MemoryRecord(
            String id,
            String ownerId,
            String mediaId,
            String mediaStatus,
            String moderationStatus,
            String mediaUrl,
            String thumbnailUrl,
            String caption,
            GeoPoint position,
            Double headingDegrees,
            Double compassDegrees,
            Double pitchDegrees,
            Double rollDegrees,
            Double gpsAccuracyMeters,
            String anchorType,
            String visibility,
            List<String> tags,
            String placeId,
            Instant capturedAt,
            Instant createdAt,
            String frameStyle) {
        this(id, ownerId, mediaId, mediaStatus, moderationStatus, mediaUrl, thumbnailUrl, caption, position,
                headingDegrees, compassDegrees, pitchDegrees, rollDegrees, gpsAccuracyMeters, anchorType,
                visibility, tags, placeId, capturedAt, createdAt, frameStyle, null, null, null, null);
    }

    MemoryRecord withDetails(String newCaption, String newVisibility) {
        return new MemoryRecord(
                id,
                ownerId,
                mediaId,
                mediaStatus,
                moderationStatus,
                mediaUrl,
                thumbnailUrl,
                newCaption,
                position,
                headingDegrees,
                compassDegrees,
                pitchDegrees,
                rollDegrees,
                gpsAccuracyMeters,
                anchorType,
                newVisibility,
                tags,
                placeId,
                capturedAt,
                createdAt,
                frameStyle,
                mediaContentType,
                mediaDurationMillis,
                altitudeAccuracyMeters,
                headingSpreadDegrees);
    }

    MemoryRecord withFrameStyle(String newFrameStyle) {
        return new MemoryRecord(
                id,
                ownerId,
                mediaId,
                mediaStatus,
                moderationStatus,
                mediaUrl,
                thumbnailUrl,
                caption,
                position,
                headingDegrees,
                compassDegrees,
                pitchDegrees,
                rollDegrees,
                gpsAccuracyMeters,
                anchorType,
                visibility,
                tags,
                placeId,
                capturedAt,
                createdAt,
                newFrameStyle,
                mediaContentType,
                mediaDurationMillis,
                altitudeAccuracyMeters,
                headingSpreadDegrees);
    }

    MemoryRecord withMediaSnapshot(String mediaStatus, String moderationStatus) {
        return new MemoryRecord(
                id,
                ownerId,
                mediaId,
                mediaStatus,
                moderationStatus,
                mediaUrl,
                thumbnailUrl,
                caption,
                position,
                headingDegrees,
                compassDegrees,
                pitchDegrees,
                rollDegrees,
                gpsAccuracyMeters,
                anchorType,
                visibility,
                tags,
                placeId,
                capturedAt,
                createdAt,
                frameStyle,
                mediaContentType,
                mediaDurationMillis,
                altitudeAccuracyMeters,
                headingSpreadDegrees);
    }
}
