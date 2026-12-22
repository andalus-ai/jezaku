package tech.kayys.jezaku.memory;

import java.time.Instant;
import java.util.List;

public final class MemoryDtos {
    private MemoryDtos() {
    }

    public record GeoPoint(double latitude, double longitude, Double altitudeMeters) {
    }

    public record MemoryAnchorConfidence(
            int score,
            String level,
            List<String> reasons,
            List<String> recommendedActions) {
    }

    public record MemoryAnchor(
            String type,
            String quality,
            boolean arReady,
            int revision,
            String source,
            Instant updatedAt,
            GeoPoint position,
            Double headingDegrees,
            Double compassDegrees,
            Double pitchDegrees,
            Double rollDegrees,
            Double gpsAccuracyMeters,
            MemoryAnchorConfidence confidence,
            Double altitudeAccuracyMeters,
            Double headingSpreadDegrees) {
        /** An anchor whose vertical accuracy and compass spread are not known. */
        public MemoryAnchor(
                String type,
                String quality,
                boolean arReady,
                int revision,
                String source,
                Instant updatedAt,
                GeoPoint position,
                Double headingDegrees,
                Double compassDegrees,
                Double pitchDegrees,
                Double rollDegrees,
                Double gpsAccuracyMeters,
                MemoryAnchorConfidence confidence) {
            this(type, quality, arReady, revision, source, updatedAt, position, headingDegrees, compassDegrees,
                    pitchDegrees, rollDegrees, gpsAccuracyMeters, confidence, null, null);
        }
    }

    public record MemoryCreateRequest(
            String ownerId,
            String mediaId,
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
            String frameStyle,
            Double altitudeAccuracyMeters,
            Double headingSpreadDegrees) {
        /** A request that does not say how accurate the altitude or the compass heading was. */
        public MemoryCreateRequest(
                String ownerId,
                String mediaId,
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
                String frameStyle) {
            this(ownerId, mediaId, mediaUrl, thumbnailUrl, caption, position, headingDegrees, compassDegrees,
                    pitchDegrees, rollDegrees, gpsAccuracyMeters, anchorType, visibility, tags, placeId, capturedAt,
                    frameStyle, null, null);
        }
    }

    public record MemoryAnchorUpdateRequest(
            String ownerId,
            GeoPoint position,
            Double headingDegrees,
            Double compassDegrees,
            Double pitchDegrees,
            Double rollDegrees,
            Double gpsAccuracyMeters,
            String anchorType,
            Double altitudeAccuracyMeters,
            Double headingSpreadDegrees) {
        /** An update that does not carry the altitude accuracy or the compass spread. */
        public MemoryAnchorUpdateRequest(
                String ownerId,
                GeoPoint position,
                Double headingDegrees,
                Double compassDegrees,
                Double pitchDegrees,
                Double rollDegrees,
                Double gpsAccuracyMeters,
                String anchorType) {
            this(ownerId, position, headingDegrees, compassDegrees, pitchDegrees, rollDegrees, gpsAccuracyMeters,
                    anchorType, null, null);
        }
    }

    /** Caption and audience of a published frame; a null field is left as it is. */
    public record MemoryDetailsUpdateRequest(String ownerId, String caption, String visibility) {
    }

    /** {@code frameStyle} null or blank returns the frame to the client's default look. */
    public record MemoryFrameStyleUpdateRequest(String ownerId, String frameStyle) {
    }

    public record MemoryMediaSnapshotUpdateRequest(String mediaStatus, String moderationStatus) {
    }

    public record MemoryMediaSnapshotUpdateResponse(
            String mediaId,
            Long sequence,
            Long previousSequence,
            boolean applied,
            boolean stale,
            int updatedCount,
            List<MemoryResponse> memories) {
    }

    public record MemoryAnchorHistoryEntry(
            String eventId,
            String memoryId,
            int revision,
            String actorUserId,
            String source,
            MemoryAnchor anchor,
            Instant recordedAt) {
    }

    public record MemoryAnchorHistoryResponse(
            String memoryId,
            int count,
            List<MemoryAnchorHistoryEntry> events) {
    }

    public record MemoryResponse(
            String id,
            String ownerId,
            String mediaId,
            String mediaStatus,
            String moderationStatus,
            boolean memoryAttachable,
            boolean publicMemoryEligible,
            String mediaUrl,
            String thumbnailUrl,
            String caption,
            GeoPoint position,
            Double headingDegrees,
            Double compassDegrees,
            MemoryAnchor anchor,
            String visibility,
            List<String> tags,
            String placeId,
            String frameStyle,
            String mediaContentType,
            Long mediaDurationMillis,
            Instant capturedAt,
            Instant createdAt,
            double distanceMeters,
            double bearingDegrees) {
    }

    public record MiniMapDot(
            String id,
            String ownerId,
            String mediaId,
            String mediaStatus,
            String moderationStatus,
            boolean memoryAttachable,
            boolean publicMemoryEligible,
            String thumbnailUrl,
            MemoryAnchor anchor,
            GeoPoint position,
            double distanceMeters,
            double bearingDegrees,
            double relativeX,
            double relativeY,
            Instant capturedAt,
            String frameStyle,
            String mediaContentType,
            Long mediaDurationMillis) {
    }

    public record MemoryMinimapDot(
            String id,
            String ownerId,
            String mediaId,
            String mediaStatus,
            String moderationStatus,
            boolean memoryAttachable,
            boolean publicMemoryEligible,
            String mediaUrl,
            String thumbnailUrl,
            String caption,
            GeoPoint position,
            Double headingDegrees,
            Double compassDegrees,
            MemoryAnchor anchor,
            List<String> tags,
            String placeId,
            double distanceMeters,
            double distanceRatio,
            boolean perimeter,
            double bearingDegrees,
            double relativeBearingDegrees,
            double relativeX,
            double relativeY,
            Double altitudeDeltaMeters,
            Instant capturedAt,
            String frameStyle) {
    }

    public record MemoryMinimapSummary(
            int dotCount,
            int clusterCount,
            int perimeterCount,
            int arReadyCount,
            Double nearestDistanceMeters,
            Double farthestDistanceMeters) {
    }

    public record MemoryMinimapCluster(
            int sectorIndex,
            double startRelativeBearingDegrees,
            double endRelativeBearingDegrees,
            double centerRelativeBearingDegrees,
            int count,
            int perimeterCount,
            int arReadyCount,
            double nearestDistanceMeters,
            double farthestDistanceMeters,
            double relativeX,
            double relativeY,
            String representativeMemoryId,
            String representativeMediaId,
            String representativeThumbnailUrl) {
    }

    /** Who owns a memory; used by other services to decide who may interact with it. */
    public record MemoryOwnerResponse(String memoryId, String ownerId) {
    }

    public record MemoryMinimapResponse(
            GeoPoint center,
            Double headingDegrees,
            Double compassDegrees,
            double orientationDegrees,
            double radiusMeters,
            String excludedOwnerId,
            int count,
            int totalAvailableCount,
            boolean truncated,
            MemoryMinimapSummary summary,
            List<MemoryMinimapCluster> clusters,
            List<MemoryMinimapDot> dots) {
    }

    public record MemoryFeedResponse(String userId, int count, List<MemoryResponse> memories) {
    }
}
