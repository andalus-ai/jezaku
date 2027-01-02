package tech.kayys.jezaku.spatial;

import io.smallrye.mutiny.Uni;
import jakarta.annotation.PostConstruct;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.ws.rs.WebApplicationException;
import jakarta.ws.rs.BadRequestException;
import jakarta.ws.rs.NotFoundException;
import org.eclipse.microprofile.config.inject.ConfigProperty;
import tech.kayys.jezaku.spatial.SpatialDtos.AnchorCreateRequest;
import tech.kayys.jezaku.spatial.SpatialDtos.AnchorResponse;
import tech.kayys.jezaku.spatial.SpatialDtos.GeoPoint;
import tech.kayys.jezaku.spatial.SpatialDtos.PlaceDetail;
import tech.kayys.jezaku.spatial.SpatialDtos.PlaceSummary;
import tech.kayys.jezaku.spatial.SpatialDtos.SourceBreakdown;
import tech.kayys.jezaku.spatial.SpatialDtos.TrailCompletionRequest;
import tech.kayys.jezaku.spatial.SpatialDtos.TrailHistoryEntry;
import tech.kayys.jezaku.spatial.SpatialDtos.TrailHistoryResponse;
import tech.kayys.jezaku.spatial.SpatialDtos.TrailHistorySummary;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

import static tech.kayys.jezaku.geo.GeoMath.distanceMeters;
import static tech.kayys.jezaku.geo.GeoMath.normalizeDegrees;
import static tech.kayys.jezaku.geo.GeoMath.round1;
import static tech.kayys.jezaku.geo.GeoMath.validateLatLng;
import static tech.kayys.jezaku.taxonomy.JezakuChoices.VISIBILITIES;
import static tech.kayys.jezaku.validation.RequestParams.normalizePositiveDouble;

@ApplicationScoped
public class SpatialService {
    private static final double DEFAULT_DISTANCE = 0;
    private static final int MAX_HISTORY = 100;
    private static final int MAX_STOPS = 200;
    private static final int MAX_ID = 120;
    private static final int MAX_TITLE = 200;
    private static final int MAX_URL = 2048;
    private static final int MAX_SOURCE = 48;
    private static final int MAX_WALL_ID = 160;
    /** Metres per degree of latitude is at least 110.5 km; the smaller figure only widens the search box. */
    private static final double METERS_PER_DEGREE = 110_000.0;

    private final SpatialSafety spatialSafety;
    private final SpatialRepository repository;
    /** The place catalog is demo content: there is no authoring or ingestion path for places yet. */
    private final Map<String, PlaceRecord> places = new ConcurrentHashMap<>();

    /**
     * Demo places and anchors are loaded unless {@code jezaku.spatial.seed-demo-data} says otherwise. When it is not
     * set they are loaded only without a database, so a database-backed deployment never shows invented places.
     */
    @ConfigProperty(name = "jezaku.spatial.seed-demo-data")
    Optional<Boolean> seedDemoData = Optional.empty();

    @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false")
    boolean databaseActive;

    @Inject
    public SpatialService(SpatialSafety spatialSafety, SpatialRepository repository) {
        this.spatialSafety = spatialSafety;
        this.repository = repository;
    }

    /** Keeps isolated domain tests independent from the remote Safety service; in-memory store with demo data. */
    public SpatialService(SpatialSafety spatialSafety) {
        this(spatialSafety, new InMemorySpatialRepository());
        seedPlaces();
        seedAnchors();
    }

    public SpatialService() {
        this(SpatialSafety.allowAll());
    }

    @PostConstruct
    void initialize() {
        if (seedDemoData.orElse(!databaseActive)) {
            seedPlaces();
            seedAnchors();
        }
    }

    public Uni<List<AnchorResponse>> nearbyAnchors(double latitude, double longitude, double radiusMeters) {
        return nearbyAnchors(latitude, longitude, radiusMeters, null);
    }

    /** Anchors within the radius that {@code viewerId} may see ({@code null}: public anchors only). */
    public Uni<List<AnchorResponse>> nearbyAnchors(
            double latitude,
            double longitude,
            double radiusMeters,
            String viewerId) {
        return Uni.createFrom().item(() -> {
            validateLatLng(latitude, longitude);
            final var radius = normalizeRadius(radiusMeters);
            List<AnchorRecord> candidates = new ArrayList<>();
            for (double[] box : searchBoxes(latitude, longitude, radius)) {
                candidates.addAll(repository.findVisibleAnchorsInBox(viewerId, box[0], box[1], box[2], box[3]));
            }
            // The box only narrows the query; the exact distance decides.
            List<AnchorRecord> inRange = candidates.stream()
                    .filter(anchor -> distanceMeters(latitude, longitude,
                            anchor.position().latitude(), anchor.position().longitude()) <= radius)
                    .toList();
            List<AnchorRecord> permitted = spatiallyPermitted(
                    inRange, spatialSafety.evaluate("DISCOVER", positionsOfAnchors(inRange)));
            return permitted.stream()
                    .map(anchor -> anchorResponse(anchor,
                            distanceMeters(latitude, longitude, anchor.position().latitude(), anchor.position().longitude())))
                    .sorted(Comparator.comparingDouble(AnchorResponse::distanceMeters))
                    .toList();
        });
    }

    public Uni<AnchorResponse> createAnchor(AnchorCreateRequest request) {
        return Uni.createFrom().item(() -> {
            final var ownerId = limited(requireText(request.ownerId(), "ownerId"), "ownerId", MAX_ID);
            final var title = limited(requireText(request.title(), "title"), "title", MAX_TITLE);
            final var position = requirePosition(request.position());
            final var visibility = defaultText(request.visibility(), "private").toLowerCase(Locale.ROOT);
            if (!VISIBILITIES.contains(visibility)) {
                throw new BadRequestException("visibility must be public, friends, or private");
            }
            final var mediaUrl = limited(defaultText(request.mediaUrl(), ""), "mediaUrl", MAX_URL);
            final var placeId = limitedOptional(normalizeOptional(request.placeId()), "placeId", MAX_ID);
            final var heading = normalizeDegrees(request.headingDegrees(), "headingDegrees");
            spatialSafety.requirePublishPermitted(position);
            final var id = "anchor_" + UUID.randomUUID();
            final var anchor = new AnchorRecord(
                    id,
                    ownerId,
                    title,
                    mediaUrl,
                    position,
                    heading,
                    visibility,
                    placeId,
                    Instant.now().truncatedTo(ChronoUnit.MICROS));
            repository.saveAnchor(anchor);
            return anchorResponse(anchor, DEFAULT_DISTANCE);
        });
    }

    public Uni<TrailHistoryEntry> recordTrailCompletion(TrailCompletionRequest request) {
        return Uni.createFrom().item(() -> {
            final var userId = limited(requireText(request.userId(), "userId"), "userId", MAX_ID);
            final var title = limited(defaultText(request.title(), "AR trail"), "title", MAX_TITLE);
            final var source = limited(normalizeSource(request.source()), "source", MAX_SOURCE);
            final var memoryIds = normalizeMemoryIds(request.memoryIds());
            if (memoryIds.size() < 2) {
                throw new BadRequestException("memoryIds must contain at least two stops");
            }
            if (memoryIds.size() > MAX_STOPS) {
                throw new BadRequestException("memoryIds must contain at most " + MAX_STOPS + " stops");
            }
            final var startedAt = requireInstant(request.startedAt(), "startedAt").truncatedTo(ChronoUnit.MICROS);
            final var finishedAt = requireInstant(request.finishedAt(), "finishedAt").truncatedTo(ChronoUnit.MICROS);
            if (finishedAt.isBefore(startedAt)) {
                throw new BadRequestException("finishedAt must not be before startedAt");
            }

            final var trail = new TrailRecord(
                    "trail_" + UUID.randomUUID(),
                    userId,
                    title,
                    source,
                    List.copyOf(memoryIds),
                    startedAt,
                    finishedAt,
                    limitedOptional(normalizeOptional(request.sourceWallId()), "sourceWallId", MAX_WALL_ID));
            repository.saveTrail(trail);
            return trailEntry(trail, Set.of());
        });
    }

    public Uni<TrailHistoryResponse> trailHistory(String userId) {
        return Uni.createFrom().item(() -> trailHistoryResponse(requireText(userId, "userId")));
    }

    public Uni<TrailHistoryResponse> clearTrailHistory(String userId) {
        return Uni.createFrom().item(() -> {
            final var normalizedUserId = requireText(userId, "userId");
            repository.deleteTrailsByUser(normalizedUserId);
            return trailHistoryResponse(normalizedUserId);
        });
    }

    public Uni<TrailHistoryEntry> saveTrail(String userId, String trailId) {
        return Uni.createFrom().item(() -> {
            final var normalizedUserId = requireText(userId, "userId");
            final var normalizedTrailId = requireText(trailId, "trailId");
            final var trail = trailForUser(normalizedUserId, normalizedTrailId);
            repository.saveTrailMark(normalizedUserId, normalizedTrailId);
            return trailEntry(trail, repository.findSavedTrailIds(normalizedUserId));
        });
    }

    public Uni<List<TrailHistoryEntry>> savedTrails(String userId) {
        return Uni.createFrom().item(() -> {
            final var normalizedUserId = requireText(userId, "userId");
            // Everything returned here is saved by definition.
            final var savedIds = repository.findSavedTrailIds(normalizedUserId);
            return repository.findSavedTrails(normalizedUserId).stream()
                    .map(trail -> trailEntry(trail, savedIds))
                    .toList();
        });
    }

    public Uni<Void> unsaveTrail(String userId, String trailId) {
        return Uni.createFrom().voidItem()
                .invoke(() -> {
                    final var normalizedUserId = requireText(userId, "userId");
                    final var normalizedTrailId = requireText(trailId, "trailId");
                    trailForUser(normalizedUserId, normalizedTrailId);
                    repository.removeTrailMark(normalizedUserId, normalizedTrailId);
                });
    }

    public Uni<List<PlaceSummary>> nearbyPlaces(double latitude, double longitude, double radiusMeters) {
        return nearbyPlaces(latitude, longitude, radiusMeters, null);
    }

    public Uni<List<PlaceSummary>> nearbyPlaces(
            double latitude,
            double longitude,
            double radiusMeters,
            String viewerId) {
        return Uni.createFrom().item(() -> {
            validateLatLng(latitude, longitude);
            final var radius = normalizeRadius(radiusMeters);
            List<PlaceRecord> candidates = places.values().stream()
                    .filter(place -> distanceMeters(latitude, longitude,
                            place.center.latitude(), place.center.longitude()) <= radius)
                    .toList();
            List<PlaceRecord> permitted = spatiallyPermitted(
                    candidates, spatialSafety.evaluate("DISCOVER", positionsOfPlaces(candidates)));
            Set<String> permittedPlaceIds = permitted.stream().map(PlaceRecord::id)
                    .collect(java.util.stream.Collectors.toSet());
            List<AnchorRecord> anchorCandidates = repository.findVisibleAnchorsByPlaces(viewerId, permittedPlaceIds);
            List<AnchorRecord> visibleAnchors = spatiallyPermitted(
                    anchorCandidates, spatialSafety.evaluate("RENDER", positionsOfAnchors(anchorCandidates)));
            return permitted.stream()
                    .map(place -> placeSummary(place,
                            distanceMeters(latitude, longitude, place.center.latitude(), place.center.longitude()),
                            visibleAnchors))
                    .sorted(Comparator.comparingDouble(PlaceSummary::distanceMeters))
                    .toList();
        });
    }

    public Uni<PlaceDetail> placeDetail(String placeId) {
        return placeDetail(placeId, null);
    }

    /**
     * Place detail for {@code viewerId} ({@code null}: anonymous). Anchors are the ones the viewer may see; recent
     * trails are the viewer's own, never other users' activity.
     */
    public Uni<PlaceDetail> placeDetail(String placeId, String viewerId) {
        return Uni.createFrom().item(() -> {
            final var normalizedPlaceId = requireText(placeId, "placeId");
            final var place = places.get(normalizedPlaceId);
            if (place == null) {
                throw new NotFoundException("place not found");
            }
            List<String> placeDecision = spatialSafety.evaluate("DISCOVER", List.of(place.center));
            if (spatiallyPermitted(List.of(place), placeDecision).isEmpty()) {
                throw new NotFoundException("place not found");
            }
            List<AnchorRecord> anchorCandidates = repository.findVisibleAnchorsByPlaces(viewerId, Set.of(normalizedPlaceId));
            List<AnchorRecord> visibleAnchors = spatiallyPermitted(
                    anchorCandidates, spatialSafety.evaluate("RENDER", positionsOfAnchors(anchorCandidates)));
            final var placeAnchors = visibleAnchors.stream()
                    .map(anchor -> anchorResponse(anchor, DEFAULT_DISTANCE))
                    .sorted(Comparator.comparing(AnchorResponse::createdAt).reversed())
                    .toList();
            Set<String> visibleAnchorIds = visibleAnchors.stream()
                    .map(AnchorRecord::id).collect(java.util.stream.Collectors.toSet());
            final var recentTrails = viewerId == null ? List.<TrailHistoryEntry>of()
                    : trailEntries(viewerId, repository.findUserTrailsTouching(viewerId, visibleAnchorIds, 10));
            return new PlaceDetail(placeSummary(place, DEFAULT_DISTANCE, visibleAnchors),
                    placeAnchors, recentTrails);
        });
    }

    /**
     * Query boxes covering the circle, as {min latitude, max latitude, min longitude, max longitude}. Two boxes when
     * the circle crosses the antimeridian, one covering every longitude near a pole.
     */
    static List<double[]> searchBoxes(double latitude, double longitude, double radiusMeters) {
        double latDelta = radiusMeters / METERS_PER_DEGREE;
        double minLat = Math.max(-90.0, latitude - latDelta);
        double maxLat = Math.min(90.0, latitude + latDelta);
        double widestLat = Math.max(Math.abs(minLat), Math.abs(maxLat));
        double cos = Math.cos(Math.toRadians(widestLat));
        if (latitude - latDelta <= -90.0 || latitude + latDelta >= 90.0 || cos < 1e-6
                || radiusMeters / (METERS_PER_DEGREE * cos) >= 180.0) {
            return List.of(new double[] {minLat, maxLat, -180.0, 180.0});
        }
        double lonDelta = radiusMeters / (METERS_PER_DEGREE * cos);
        double minLon = longitude - lonDelta;
        double maxLon = longitude + lonDelta;
        if (minLon < -180.0) {
            return List.of(new double[] {minLat, maxLat, minLon + 360.0, 180.0},
                    new double[] {minLat, maxLat, -180.0, maxLon});
        }
        if (maxLon > 180.0) {
            return List.of(new double[] {minLat, maxLat, minLon, 180.0},
                    new double[] {minLat, maxLat, -180.0, maxLon - 360.0});
        }
        return List.of(new double[] {minLat, maxLat, minLon, maxLon});
    }

    private List<GeoPoint> positionsOfAnchors(List<AnchorRecord> records) {
        return records.stream().map(AnchorRecord::position).toList();
    }

    private List<GeoPoint> positionsOfPlaces(List<PlaceRecord> records) {
        return records.stream().map(PlaceRecord::center).toList();
    }

    private <T> List<T> spatiallyPermitted(List<T> candidates, List<String> outcomes) {
        if (outcomes == null || outcomes.size() != candidates.size()
                || outcomes.stream().anyMatch(outcome -> outcome == null
                        || !Set.of("ALLOWED", "CAUTION", "RESTRICTED", "PROHIBITED", "EMERGENCY_LOCKDOWN")
                                .contains(outcome))) {
            throw new WebApplicationException("Spatial safety returned an incomplete decision set", 503);
        }
        List<T> permitted = new ArrayList<>();
        for (int index = 0; index < candidates.size(); index++) {
            if (isPermitted(outcomes.get(index))) {
                permitted.add(candidates.get(index));
            }
        }
        return List.copyOf(permitted);
    }

    private boolean isPermitted(String outcome) {
        return "ALLOWED".equals(outcome) || "CAUTION".equals(outcome);
    }

    private TrailHistoryResponse trailHistoryResponse(String userId) {
        final var userTrails = trailEntries(userId, repository.findTrailsByUser(userId, MAX_HISTORY));
        return new TrailHistoryResponse(userId, summary(userId), userTrails);
    }

    private List<TrailHistoryEntry> trailEntries(String userId, List<TrailRecord> records) {
        final var savedIds = repository.findSavedTrailIds(userId);
        return records.stream().map(trail -> trailEntry(trail, savedIds)).toList();
    }

    private TrailHistorySummary summary(String userId) {
        final var stats = repository.trailStats(userId);
        final var sources = stats.sourceCounts().entrySet().stream()
                .map(entry -> new SourceBreakdown(entry.getKey(), sourceLabel(entry.getKey()), entry.getValue()))
                .sorted(Comparator
                        .comparingInt(SourceBreakdown::completedTrailCount)
                        .reversed()
                        .thenComparing(SourceBreakdown::source))
                .toList();
        return new TrailHistorySummary(
                stats.completedTrailCount(),
                stats.reachedStopCount(),
                stats.totalElapsedSeconds(),
                stats.fastestTrailId(),
                stats.latestTrailId(),
                sources);
    }

    private TrailRecord trailForUser(String userId, String trailId) {
        final var trail = repository.findTrail(trailId);
        if (trail == null || !trail.userId().equals(userId)) {
            throw new NotFoundException("trail not found");
        }
        return trail;
    }

    private AnchorResponse anchorResponse(AnchorRecord anchor, double distanceMeters) {
        return new AnchorResponse(
                anchor.id(),
                anchor.ownerId(),
                anchor.title(),
                anchor.mediaUrl(),
                anchor.position(),
                anchor.headingDegrees(),
                anchor.visibility(),
                anchor.placeId(),
                roundDistance(distanceMeters),
                anchor.createdAt());
    }

    private TrailHistoryEntry trailEntry(TrailRecord trail, Set<String> savedTrailIds) {
        return new TrailHistoryEntry(
                trail.id(),
                trail.userId(),
                trail.title(),
                trail.source(),
                sourceLabel(trail.source()),
                trail.memoryIds(),
                trail.memoryIds().size(),
                trail.elapsedSeconds(),
                trail.startedAt(),
                trail.finishedAt(),
                trail.sourceWallId(),
                savedTrailIds.contains(trail.id()));
    }

    private PlaceSummary placeSummary(
            PlaceRecord place,
            double distanceMeters,
            List<AnchorRecord> visibleAnchors) {
        Set<String> visibleAnchorIds = visibleAnchors.stream()
                .filter(anchor -> place.id.equals(anchor.placeId()))
                .map(AnchorRecord::id)
                .collect(java.util.stream.Collectors.toSet());
        final var anchorCount = visibleAnchorIds.size();
        // A count over all users' trails; it carries no identities.
        final var trailCount = repository.countTrailsTouching(visibleAnchorIds);
        return new PlaceSummary(
                place.id,
                place.name,
                place.category,
                place.center,
                anchorCount,
                trailCount,
                place.wallCount,
                roundDistance(distanceMeters));
    }

    private void seedPlaces() {
        places.put("place_bandung_campus", new PlaceRecord(
                "place_bandung_campus",
                "Bandung Campus Walk",
                "campus",
                new GeoPoint(-6.91755, 107.61905, 714.0),
                2));
        places.put("place_rooftop_lane", new PlaceRecord(
                "place_rooftop_lane",
                "Rooftop Lane",
                "social",
                new GeoPoint(-6.91712, 107.61941, 724.0),
                1));
    }

    private void seedAnchors() {
        final var now = Instant.parse("2026-05-29T12:00:00Z");
        seedAnchor(new AnchorRecord(
                "anchor_courtyard",
                "demo-user",
                "Courtyard sketch",
                "https://cdn.jezaku.local/courtyard.jpg",
                new GeoPoint(-6.91755, 107.61905, 714.0),
                56.0,
                "public",
                "place_bandung_campus",
                now.minusSeconds(3600)));
        seedAnchor(new AnchorRecord(
                "anchor_rooftop",
                "demo-user",
                "Rooftop sunset",
                "https://cdn.jezaku.local/rooftop.jpg",
                new GeoPoint(-6.91712, 107.61941, 724.0),
                82.0,
                "friends",
                "place_rooftop_lane",
                now.minusSeconds(2500)));
        seedAnchor(new AnchorRecord(
                "anchor_private",
                "family-user",
                "Family mural",
                "https://cdn.jezaku.local/mural.jpg",
                new GeoPoint(-6.91783, 107.61878, 713.0),
                212.0,
                "private",
                "place_bandung_campus",
                now.minusSeconds(1200)));
    }

    private void seedAnchor(AnchorRecord anchor) {
        repository.saveAnchor(anchor);
    }

    private static GeoPoint requirePosition(GeoPoint position) {
        if (position == null) {
            throw new BadRequestException("position is required");
        }
        validateLatLng(position.latitude(), position.longitude());
        return position;
    }

    private static double normalizeRadius(double radiusMeters) {
        return normalizePositiveDouble(radiusMeters, 5_000.0, "radiusMeters", "radiusMeters must be positive");
    }

    private static String requireText(String value, String fieldName) {
        final var normalized = normalizeOptional(value);
        if (normalized == null) {
            throw new BadRequestException(fieldName + " is required");
        }
        return normalized;
    }

    private static String limited(String value, String fieldName, int maxLength) {
        if (value.length() > maxLength) {
            throw new BadRequestException(fieldName + " must contain at most " + maxLength + " characters");
        }
        return value;
    }

    private static String limitedOptional(String value, String fieldName, int maxLength) {
        return value == null ? null : limited(value, fieldName, maxLength);
    }

    private static Instant requireInstant(Instant value, String fieldName) {
        if (value == null) {
            throw new BadRequestException(fieldName + " is required");
        }
        return value;
    }

    private static String defaultText(String value, String fallback) {
        final var normalized = normalizeOptional(value);
        return normalized == null ? fallback : normalized;
    }

    private static String normalizeOptional(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return value.trim();
    }

    private static List<String> normalizeMemoryIds(List<String> memoryIds) {
        if (memoryIds == null || memoryIds.isEmpty()) {
            throw new BadRequestException("memoryIds are required");
        }
        final var uniqueIds = new LinkedHashSet<String>();
        for (final var memoryId : memoryIds) {
            final var normalized = normalizeOptional(memoryId);
            if (normalized != null) {
                uniqueIds.add(normalized);
            }
        }
        return new ArrayList<>(uniqueIds);
    }

    private static String normalizeSource(String source) {
        return defaultText(source, "custom")
                .toLowerCase(Locale.ROOT)
                .replace('-', '_')
                .replace(' ', '_');
    }

    private static String sourceLabel(String source) {
        return switch (source) {
            case "nearby" -> "Nearby";
            case "camera" -> "Camera";
            case "discover" -> "Discover";
            case "gallery" -> "Gallery";
            case "search" -> "Search";
            case "virtual_wall" -> "Virtual Wall";
            case "memory_details" -> "Memory Details";
            default -> "Custom";
        };
    }

    private static double roundDistance(double distanceMeters) {
        return round1(distanceMeters);
    }

    private record PlaceRecord(
            String id,
            String name,
            String category,
            GeoPoint center,
            int wallCount) {
    }
}
