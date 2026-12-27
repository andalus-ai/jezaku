package tech.kayys.jezaku.memory;

import io.smallrye.mutiny.Uni;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import org.eclipse.microprofile.config.inject.ConfigProperty;
import jakarta.ws.rs.BadRequestException;
import jakarta.ws.rs.ForbiddenException;
import jakarta.ws.rs.NotFoundException;
import jakarta.ws.rs.WebApplicationException;
import tech.kayys.jezaku.geo.GeoBounds;
import tech.kayys.jezaku.contract.MediaMemorySnapshotContracts.MemoryMediaSnapshotApplyResponse;
import tech.kayys.jezaku.contract.MediaMemorySnapshotContracts.MemoryMediaSnapshotBatchItem;
import tech.kayys.jezaku.contract.MediaMemorySnapshotContracts.MemoryMediaSnapshotBatchRequest;
import tech.kayys.jezaku.memory.MemoryDtos.GeoPoint;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchor;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchorConfidence;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchorHistoryEntry;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchorHistoryResponse;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryAnchorUpdateRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryCreateRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryDetailsUpdateRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryFeedResponse;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryFrameStyleUpdateRequest;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMediaSnapshotUpdateRequest;
import tech.kayys.jezaku.memory.MemoryMediaSnapshotRules.NormalizedMediaSnapshot;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMediaSnapshotUpdateResponse;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapCluster;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapDot;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryMinimapResponse;
import tech.kayys.jezaku.memory.MemoryDtos.MemoryResponse;
import tech.kayys.jezaku.memory.MemoryDtos.MiniMapDot;
import tech.kayys.jezaku.spatial.AnchorConfidencePolicy;
import tech.kayys.jezaku.spatial.AnchorConfidencePolicy.AnchorConfidence;

import java.time.Instant;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.function.Predicate;
import java.util.stream.Collectors;
import java.util.UUID;

import static tech.kayys.jezaku.memory.MemoryMediaSnapshotRules.latestSnapshot;
import static tech.kayys.jezaku.memory.MemoryMediaSnapshotRules.normalizeBatchItem;
import static tech.kayys.jezaku.memory.MemoryMediaSnapshotRules.normalizeBatchRequest;
import static tech.kayys.jezaku.memory.MemoryMediaSnapshotRules.normalizeMediaStatus;
import static tech.kayys.jezaku.memory.MemoryMediaSnapshotRules.normalizeModerationStatus;
import static tech.kayys.jezaku.taxonomy.JezakuChoices.VISIBILITIES;
import static tech.kayys.jezaku.memory.MemoryMinimapClusters.minimapClusterSector;
import static tech.kayys.jezaku.memory.MemoryMinimapClusters.minimapClusters;
import static tech.kayys.jezaku.memory.MemoryMinimapClusters.minimapSummary;
import static tech.kayys.jezaku.geo.GeoMath.altitudeDeltaMeters;
import static tech.kayys.jezaku.geo.GeoMath.bearingDegrees;
import static tech.kayys.jezaku.geo.GeoMath.distanceRatio;
import static tech.kayys.jezaku.geo.GeoMath.distanceMeters;
import static tech.kayys.jezaku.geo.GeoMath.normalizeDegrees;
import static tech.kayys.jezaku.geo.GeoMath.orientationDegrees;
import static tech.kayys.jezaku.geo.GeoMath.relativeBearingDegrees;
import static tech.kayys.jezaku.geo.GeoMath.relativeOffset;
import static tech.kayys.jezaku.geo.GeoMath.relativeOffsetFromOrientation;
import static tech.kayys.jezaku.geo.GeoMath.round2;
import static tech.kayys.jezaku.geo.GeoMath.validateLatLng;
import static tech.kayys.jezaku.validation.RequestParams.normalizeBoundedInt;
import static tech.kayys.jezaku.validation.RequestParams.normalizeOptionalBoundedDouble;
import static tech.kayys.jezaku.validation.RequestParams.normalizePositiveDouble;
import static tech.kayys.jezaku.validation.TextParams.normalizeUniqueStrings;
import static tech.kayys.jezaku.validation.TextParams.optionalChoice;
import static tech.kayys.jezaku.validation.TextParams.optionalTrim;
import static tech.kayys.jezaku.validation.TextParams.requireText;

@ApplicationScoped
public class MemoryService {
    private static final double DEFAULT_MINIMAP_RADIUS_METERS = 100.0;
    private static final double MAX_RADIUS_METERS = 1_000.0;
    private static final int DEFAULT_MINIMAP_RESULT_LIMIT = 50;
    private static final int MAX_MINIMAP_RESULT_LIMIT = 100;
    private static final int DEFAULT_FEED_PAGE_SIZE = 50;
    private static final int MAX_FEED_PAGE_SIZE = 100;
    private static final int MAX_FEED_SAFETY_ROUNDS = 5;
    /** Tries to take the next anchor revision before reporting a conflict. */
    private static final int MAX_ANCHOR_REVISION_ATTEMPTS = 8;
    /** Rows read from the store per round trip while filling a feed page (at least; twice the page size above 25). */
    private static final int MIN_FEED_FETCH_SIZE = 50;
    /** Store reads per feed request; bounds the work when most stored memories are not visible to the viewer. */
    private static final int MAX_FEED_STORE_READS = 10;
    private static final double MINIMAP_PERIMETER_DISTANCE_RATIO = 0.85;
    private static final double MAX_GPS_ACCURACY_METERS = 10_000.0;
    private static final Set<String> ANCHOR_TYPES = Set.of("geo", "visual", "hybrid");
    private static final Set<String> MEMORY_MEDIA_PURPOSES = Set.of("memory_photo", "anchor_media");

    private final MemoryRepository repository;
    private final MemoryMediaResolver mediaResolver;
    private final MemoryAudience audience;
    private final MemoryOnSiteRule onSite;
    private final MemorySpatialSafety spatialSafety;

    /**
     * Demo memories are loaded unless {@code jezaku.memory.seed-demo-data} says otherwise. When it is not set they
     * are loaded only into the in-memory store: a real database must not receive demo rows on every start.
     */
    @Inject
    MemoryService(
            MemoryRepository repository,
            MemoryMediaResolver mediaResolver,
            MemoryAudience audience,
            MemoryOnSiteRule onSite,
            MemorySpatialSafety spatialSafety,
            @ConfigProperty(name = "jezaku.memory.seed-demo-data") Optional<Boolean> seedDemoData,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        this(repository, mediaResolver, audience, onSite, spatialSafety, seedDemoData.orElse(!databaseActive));
    }

    MemoryService(
            MemoryRepository repository,
            MemoryMediaResolver mediaResolver,
            MemoryAudience audience,
            MemoryOnSiteRule onSite,
            MemorySpatialSafety spatialSafety) {
        this(repository, mediaResolver, audience, onSite, spatialSafety, true);
    }

    MemoryService(
            MemoryRepository repository,
            MemoryMediaResolver mediaResolver,
            MemoryAudience audience,
            MemoryOnSiteRule onSite,
            MemorySpatialSafety spatialSafety,
            boolean seedDemoData) {
        this.repository = repository;
        this.mediaResolver = mediaResolver;
        this.audience = audience;
        this.onSite = onSite;
        this.spatialSafety = spatialSafety;
        if (seedDemoData) {
            seed();
        }
    }

    /** Keeps isolated domain tests independent from the remote Safety service. */
    MemoryService(
            MemoryRepository repository,
            MemoryMediaResolver mediaResolver,
            MemoryAudience audience,
            MemoryOnSiteRule onSite) {
        this(repository, mediaResolver, audience, onSite, MemorySpatialSafety.allowAll());
    }

    public Uni<MemoryResponse> create(MemoryCreateRequest request) {
        return Uni.createFrom().item(() -> {
            validateCreate(request);
            // The anchor's requested coordinates are the placement being published. The device position is
            // not treated as proof of the publisher's physical location; policy applies to the target placement.
            spatialSafety.requirePublishPermitted(request.position());
            Instant now = Instant.now();
            String id = "memory_" + UUID.randomUUID();
            String visibility = normalizeVisibility(request.visibility());
            String anchorType = anchorType(request.anchorType());
            String ownerId = requireText(request.ownerId(), "ownerId");
            String frameStyle = MemoryFrameStyle.normalize(request.frameStyle());
            MemoryMediaReference media = mediaFor(request, ownerId, visibility);
            MemoryRecord memory = new MemoryRecord(
                    id,
                    ownerId,
                    media.mediaId(),
                    media.status(),
                    media.moderationStatus(),
                    media.mediaUrl(),
                    media.thumbnailUrl(),
                    optionalTrim(request.caption(), ""),
                    request.position(),
                    normalizeDegrees(request.headingDegrees(), "headingDegrees"),
                    normalizeDegrees(request.compassDegrees(), "compassDegrees"),
                    pitchDegrees(request.pitchDegrees()),
                    rollDegrees(request.rollDegrees()),
                    gpsAccuracyMeters(request.gpsAccuracyMeters()),
                    anchorType,
                    visibility,
                    normalizeTags(request.tags()),
                    optionalTrim(request.placeId(), null),
                    request.capturedAt() == null ? now : request.capturedAt(),
                    now,
                    frameStyle,
                    media.contentType(),
                    media.durationMillis(),
                    altitudeAccuracyMeters(request.altitudeAccuracyMeters()),
                    headingSpreadDegrees(request.headingSpreadDegrees()));
            repository.save(memory);
            recordAnchorHistory(memory, memory.ownerId(), "capture", now);
            return toResponse(memory, request.position());
        });
    }

    public Uni<MemoryResponse> get(String id, Double lat, Double lng) {
        return get(id, lat, lng, null);
    }

    /** {@code viewerId} is the authenticated caller, or null when anonymous. Hidden memories look absent. */
    public Uni<MemoryResponse> get(String id, Double lat, Double lng, String viewerId) {
        return Uni.createFrom().item(() -> {
            MemoryRecord memory = repository.findById(id);
            if (memory == null
                    || !onSite.withinReach(memory, viewerId, lat, lng, Double.MAX_VALUE)
                    || !viewableBy(memory, viewerId, relationshipsTo(viewerId, memory.ownerId()))
                    || (!memory.ownerId().equals(viewerId) && !spatialSafety.isRenderPermitted(memory.position()))) {
                throw new NotFoundException("Memory not found: " + id);
            }
            GeoPoint viewer = lat == null || lng == null ? memory.position() : new GeoPoint(lat, lng, null);
            return toResponse(memory, viewer);
        });
    }

    /** The owner of a memory, regardless of visibility; only service callers reach this. */
    public Uni<MemoryDtos.MemoryOwnerResponse> owner(String id) {
        return Uni.createFrom().item(() -> {
            MemoryRecord memory = repository.findById(id);
            if (memory == null) {
                throw new NotFoundException("Memory not found: " + id);
            }
            return new MemoryDtos.MemoryOwnerResponse(memory.id(), memory.ownerId());
        });
    }

    public Uni<MemoryResponse> updateAnchor(String id, MemoryAnchorUpdateRequest request) {
        return Uni.createFrom().item(() -> {
            if (request == null) {
                throw new BadRequestException("Request body is required");
            }
            String ownerId = requireText(request.ownerId(), "ownerId");
            MemoryRecord existing = repository.findById(id);
            if (existing == null) {
                throw new NotFoundException("Memory not found: " + id);
            }
            if (!existing.ownerId().equals(ownerId)) {
                throw new ForbiddenException("Only the memory owner can update the anchor");
            }
            GeoPoint position = request.position() == null ? existing.position() : validatedPosition(request.position());
            // Relocation is a new publish operation at the destination, checked before persistence.
            spatialSafety.requirePublishPermitted(position);
            MemoryRecord updated = new MemoryRecord(
                    existing.id(),
                    existing.ownerId(),
                    existing.mediaId(),
                    existing.mediaStatus(),
                    existing.moderationStatus(),
                    existing.mediaUrl(),
                    existing.thumbnailUrl(),
                    existing.caption(),
                    position,
                    request.headingDegrees() == null
                            ? existing.headingDegrees()
                            : normalizeDegrees(request.headingDegrees(), "headingDegrees"),
                    request.compassDegrees() == null
                            ? existing.compassDegrees()
                            : normalizeDegrees(request.compassDegrees(), "compassDegrees"),
                    request.pitchDegrees() == null ? existing.pitchDegrees() : pitchDegrees(request.pitchDegrees()),
                    request.rollDegrees() == null ? existing.rollDegrees() : rollDegrees(request.rollDegrees()),
                    request.gpsAccuracyMeters() == null
                            ? existing.gpsAccuracyMeters()
                            : gpsAccuracyMeters(request.gpsAccuracyMeters()),
                    request.anchorType() == null ? existing.anchorType() : anchorType(request.anchorType()),
                    existing.visibility(),
                    existing.tags(),
                    existing.placeId(),
                    existing.capturedAt(),
                    existing.createdAt(),
                    existing.frameStyle(),
                    existing.mediaContentType(),
                    existing.mediaDurationMillis(),
                    // A new position or heading without its own accuracy must not keep the old one.
                    request.altitudeAccuracyMeters() != null
                            ? altitudeAccuracyMeters(request.altitudeAccuracyMeters())
                            : request.position() == null ? existing.altitudeAccuracyMeters() : null,
                    request.headingSpreadDegrees() != null
                            ? headingSpreadDegrees(request.headingSpreadDegrees())
                            : request.headingDegrees() == null ? existing.headingSpreadDegrees() : null);
            repository.save(updated);
            recordAnchorHistory(updated, ownerId, "refinement", Instant.now());
            return toResponse(updated, updated.position());
        });
    }

    /**
     * Changes the caption and/or audience of a published frame. Only the owner may. Placement and the photo are
     * not touched. Making a frame public needs an approved photo, as on create; narrowing the audience is always
     * allowed.
     */
    public Uni<MemoryResponse> updateDetails(String id, MemoryDetailsUpdateRequest request) {
        return Uni.createFrom().item(() -> {
            if (request == null) {
                throw new BadRequestException("Request body is required");
            }
            String ownerId = requireText(request.ownerId(), "ownerId");
            if (request.caption() == null && request.visibility() == null) {
                throw new BadRequestException("caption or visibility is required");
            }
            if (request.visibility() != null && request.visibility().isBlank()) {
                // A blank value must never fall back to the create default (public) and widen the audience.
                throw new BadRequestException("visibility must be public, friends, or private");
            }
            String visibility = request.visibility() == null ? null : normalizeVisibility(request.visibility());
            MemoryRecord existing = repository.findById(id);
            if (existing == null) {
                throw new NotFoundException("Memory not found: " + id);
            }
            if (!existing.ownerId().equals(ownerId)) {
                throw new ForbiddenException("Only the memory owner can change the memory");
            }
            String newVisibility = visibility == null ? existing.visibility() : visibility;
            if ("public".equals(newVisibility)
                    && !"public".equals(existing.visibility())
                    && existing.mediaId() != null
                    && !"approved".equals(existing.moderationStatus())) {
                throw new BadRequestException("public memory media must be approved");
            }
            String newCaption = request.caption() == null ? existing.caption() : optionalTrim(request.caption(), "");
            MemoryRecord updated = existing.withDetails(newCaption, newVisibility);
            repository.save(updated);
            return toResponse(updated, updated.position());
        });
    }

    /**
     * Changes the look of a published frame. Only the owner may; the look is cosmetic, so nothing else about the
     * frame (placement, audience, moderation) is touched and no spatial check is needed.
     */
    public Uni<MemoryResponse> updateFrameStyle(String id, MemoryFrameStyleUpdateRequest request) {
        return Uni.createFrom().item(() -> {
            if (request == null) {
                throw new BadRequestException("Request body is required");
            }
            String ownerId = requireText(request.ownerId(), "ownerId");
            MemoryRecord existing = repository.findById(id);
            if (existing == null) {
                throw new NotFoundException("Memory not found: " + id);
            }
            if (!existing.ownerId().equals(ownerId)) {
                throw new ForbiddenException("Only the memory owner can change the frame look");
            }
            MemoryRecord updated = existing.withFrameStyle(MemoryFrameStyle.normalize(request.frameStyle()));
            repository.save(updated);
            return toResponse(updated, updated.position());
        });
    }

    public Uni<MemoryAnchorHistoryResponse> anchorHistory(String id, String ownerId) {
        return Uni.createFrom().item(() -> {
            MemoryRecord memory = repository.findById(id);
            if (memory == null) {
                throw new NotFoundException("Memory not found: " + id);
            }
            String normalizedOwnerId = requireText(ownerId, "ownerId");
            if (!memory.ownerId().equals(normalizedOwnerId)) {
                throw new ForbiddenException("Only the memory owner can view anchor history");
            }
            List<MemoryAnchorHistoryEntry> events = repository.anchorHistory(id).stream()
                    .map(this::toHistoryEntry)
                    .toList();
            return new MemoryAnchorHistoryResponse(id, events.size(), events);
        });
    }

    public Uni<List<MiniMapDot>> nearbyDots(double lat, double lng, Double radiusMeters, String excludeOwnerId) {
        return nearbyDots(lat, lng, radiusMeters, excludeOwnerId, null);
    }

    public Uni<List<MiniMapDot>> nearbyDots(
            double lat,
            double lng,
            Double radiusMeters,
            String excludeOwnerId,
            String viewerId) {
        return Uni.createFrom().item(() -> {
            validateLatLng(lat, lng);
            GeoPoint origin = new GeoPoint(lat, lng, null);
            double radius = normalizeRadius(radiusMeters);
            String excludedOwner = optionalTrim(excludeOwnerId, null);
            List<MemoryRecord> candidates = readable(
                    viewerId,
                    memory -> excludedOwner == null || !memory.ownerId().equals(excludedOwner),
                    memory -> onSite.withinReach(memory, viewerId, lat, lng, radius),
                    GeoBounds.around(lat, lng, radius));
            return spatiallyPermitted(candidates, spatialSafety.evaluateDiscover(positionsOf(candidates)))
                    .stream()
                    .map(memory -> toDot(memory, origin, radius))
                    .filter(dot -> dot.distanceMeters() <= radius)
                    .sorted(Comparator.comparingDouble(MiniMapDot::distanceMeters))
                    .toList();
        });
    }

    public Uni<MemoryMinimapResponse> minimap(
            double lat,
            double lng,
            Double altitudeMeters,
            Double headingDegrees,
            Double compassDegrees,
            Double radiusMeters,
            String excludeOwnerId,
            Integer limit) {
        return minimap(lat, lng, altitudeMeters, headingDegrees, compassDegrees, radiusMeters, excludeOwnerId, limit, null);
    }

    public Uni<MemoryMinimapResponse> minimap(
            double lat,
            double lng,
            Double altitudeMeters,
            Double headingDegrees,
            Double compassDegrees,
            Double radiusMeters,
            String excludeOwnerId,
            Integer limit,
            String viewerId) {
        return Uni.createFrom().item(() -> {
            validateLatLng(lat, lng);
            GeoPoint origin = new GeoPoint(lat, lng, altitudeMeters);
            Double heading = normalizeDegrees(headingDegrees, "headingDegrees");
            Double compass = normalizeDegrees(compassDegrees, "compassDegrees");
            double orientation = orientationDegrees(heading, compass);
            double radius = normalizeRadius(radiusMeters);
            int normalizedLimit = normalizeMinimapLimit(limit);
            String excludedOwner = optionalTrim(excludeOwnerId, null);
            List<MemoryRecord> candidates = readable(
                    viewerId,
                    memory -> excludedOwner == null || !memory.ownerId().equals(excludedOwner),
                    memory -> onSite.withinReach(memory, viewerId, lat, lng, radius),
                    GeoBounds.around(lat, lng, radius));
            List<MemoryMinimapDot> available = spatiallyPermitted(
                    candidates, spatialSafety.evaluateDiscover(positionsOf(candidates)))
                    .stream()
                    .map(memory -> toMinimapDot(memory, origin, orientation, radius))
                    .filter(dot -> dot.distanceMeters() <= radius)
                    .sorted(Comparator.comparingDouble(MemoryMinimapDot::distanceMeters))
                    .toList();
            List<MemoryMinimapDot> dots = available.stream()
                    .limit(normalizedLimit)
                    .toList();
            List<MemoryMinimapCluster> clusters = minimapClusters(dots, radius);
            return new MemoryMinimapResponse(
                    origin,
                    heading,
                    compass,
                    orientation,
                    radius,
                    excludedOwner,
                    dots.size(),
                    available.size(),
                    available.size() > dots.size(),
                    minimapSummary(dots, clusters),
                    clusters,
                    dots);
        });
    }

    public Uni<MemoryFeedResponse> userMemories(String userId) {
        return userMemories(userId, null);
    }

    public Uni<MemoryFeedResponse> userMemories(String userId, String viewerId) {
        return Uni.createFrom().item(() -> {
            String normalizedUserId = requireText(userId, "userId");
            if (onSite.appliesTo(viewerId) && !viewerId.equals(normalizedUserId)) {
                // Other people's frames are not browsable from afar; they are read on site, one by one.
                return new MemoryFeedResponse(normalizedUserId, 0, List.of());
            }
            Map<String, MemoryRelationship> relationships = relationshipsTo(viewerId, normalizedUserId);
            List<MemoryRecord> profileCandidates = repository.findByOwner(normalizedUserId).stream()
                    .filter(memory -> viewableBy(memory, viewerId, relationships))
                    // The owner's profile is their gallery; other users' public profiles are render surfaces.
                    .sorted(Comparator.comparing(MemoryRecord::capturedAt).reversed())
                    .toList();
            // Owners retain their unrestricted gallery; only another person's profile is a render surface.
            List<MemoryRecord> renderable = normalizedUserId.equals(viewerId)
                    ? profileCandidates
                    : spatiallyPermitted(
                            profileCandidates, spatialSafety.evaluateRender(positionsOf(profileCandidates)));
            List<MemoryResponse> result = renderable.stream()
                    .map(memory -> toResponse(memory, memory.position()))
                    .toList();
            return new MemoryFeedResponse(normalizedUserId, result.size(), result);
        });
    }

    public Uni<List<MemoryResponse>> feed(Double lat, Double lng) {
        return feed(lat, lng, null);
    }

    /** The first page of the global feed at the default page size. */
    public Uni<List<MemoryResponse>> feed(Double lat, Double lng, String viewerId) {
        return feedPage(lat, lng, viewerId, null, null).map(MemoryFeedPage::items);
    }

    /**
     * One page of the global feed, newest capture first. The audience, moderation and on-site rules apply to every
     * candidate as before; only one page of candidates at a time is then sent to the spatial safety check, so the
     * listing no longer fails closed just because many public memories exist.
     *
     * <p>Candidates the safety check refuses are skipped and the page is topped up from the next candidates, up to
     * {@link #MAX_FEED_SAFETY_ROUNDS} checks per request; after that the page is returned as it stands, with a cursor
     * if candidates remain. A malformed spatial safety answer still fails the whole request with 503.
     */
    public Uni<MemoryFeedPage> feedPage(Double lat, Double lng, String viewerId, Integer limit, String cursor) {
        return Uni.createFrom().item(() -> {
            int pageSize = normalizeBoundedInt(limit, DEFAULT_FEED_PAGE_SIZE, 1, MAX_FEED_PAGE_SIZE, "limit");
            MemoryFeedCursor after = MemoryFeedCursor.parse(cursor);
            GeoPoint viewer = lat == null || lng == null ? null : new GeoPoint(lat, lng, null);
            int fetchSize = Math.max(pageSize * 2, MIN_FEED_FETCH_SIZE);
            List<MemoryRecord> page = new java.util.ArrayList<>();
            String next = null;
            int safetyRounds = 0;
            for (int reads = 0; reads < MAX_FEED_STORE_READS; reads++) {
                // One more row than asked for tells whether the store has anything beyond this batch.
                List<MemoryRecord> fetched = repository.findFeedBatch(
                        after == null ? null : after.capturedAt(), after == null ? null : after.id(), fetchSize + 1);
                boolean more = fetched.size() > fetchSize;
                List<MemoryRecord> batch = more ? fetched.subList(0, fetchSize) : fetched;
                if (batch.isEmpty()) {
                    break;
                }
                // The store only orders and bounds the candidates; who may see them is decided here, per batch.
                List<MemoryRecord> ordered = readable(
                                batch,
                                viewerId,
                                memory -> true,
                                memory -> onSite.withinReach(memory, viewerId, lat, lng, Double.MAX_VALUE))
                        .stream()
                        .sorted(MemoryFeedCursor.ORDER)
                        .toList();
                int examined = 0;
                while (page.size() < pageSize && examined < ordered.size() && safetyRounds < MAX_FEED_SAFETY_ROUNDS) {
                    int take = Math.min(pageSize - page.size(), ordered.size() - examined);
                    List<MemoryRecord> chunk = ordered.subList(examined, examined + take);
                    page.addAll(spatiallyPermitted(chunk, spatialSafety.evaluateDiscover(positionsOf(chunk))));
                    examined += take;
                    safetyRounds++;
                }
                MemoryFeedCursor last = MemoryFeedCursor.of(batch.get(batch.size() - 1));
                if (examined < ordered.size()) {
                    // Stopped inside this batch: the page is full or the safety checks for this request are used up.
                    next = (examined == 0 ? after : MemoryFeedCursor.of(ordered.get(examined - 1))).encode();
                    break;
                }
                if (!more) {
                    break;
                }
                after = last;
                if (page.size() >= pageSize || safetyRounds >= MAX_FEED_SAFETY_ROUNDS || reads == MAX_FEED_STORE_READS - 1) {
                    next = last.encode();
                    break;
                }
            }
            List<MemoryResponse> items = page.stream()
                    .map(memory -> toResponse(memory, viewer == null ? memory.position() : viewer))
                    .toList();
            return new MemoryFeedPage(items, next);
        });
    }

    public Uni<MemoryMediaSnapshotUpdateResponse> updateMediaSnapshot(
            String mediaId,
            MemoryMediaSnapshotUpdateRequest request) {
        return Uni.createFrom().item(() -> {
            String normalizedMediaId = requireText(mediaId, "mediaId");
            String mediaStatus = normalizeMediaStatus(request);
            String moderationStatus = normalizeModerationStatus(request);
            return applyMediaSnapshot(normalizedMediaId, mediaStatus, moderationStatus);
        });
    }

    public Uni<MemoryMediaSnapshotApplyResponse<MemoryMediaSnapshotUpdateResponse>> updateMediaSnapshots(
            MemoryMediaSnapshotBatchRequest request) {
        return Uni.createFrom().item(() -> {
            List<MemoryMediaSnapshotBatchItem> snapshots = normalizeBatchRequest(request);
            Map<String, NormalizedMediaSnapshot> latestByMediaId = new LinkedHashMap<>();
            for (MemoryMediaSnapshotBatchItem item : snapshots) {
                NormalizedMediaSnapshot snapshot = normalizeBatchItem(item);
                latestByMediaId.merge(snapshot.mediaId(), snapshot, MemoryMediaSnapshotRules::latestSnapshot);
            }
            List<MemoryMediaSnapshotUpdateResponse> results = latestByMediaId.values().stream()
                    .map(this::applyMediaSnapshot)
                    .toList();
            int appliedCount = (int) results.stream()
                    .filter(MemoryMediaSnapshotUpdateResponse::applied)
                    .count();
            int staleCount = (int) results.stream()
                    .filter(MemoryMediaSnapshotUpdateResponse::stale)
                    .count();
            int totalUpdatedCount = results.stream()
                    .mapToInt(MemoryMediaSnapshotUpdateResponse::updatedCount)
                    .sum();
            Long lastAppliedSequence = results.stream()
                    .filter(MemoryMediaSnapshotUpdateResponse::applied)
                    .map(MemoryMediaSnapshotUpdateResponse::sequence)
                    .filter(sequence -> sequence != null)
                    .max(Long::compareTo)
                    .orElse(null);
            List<String> unmatchedMediaIds = results.stream()
                    .filter(MemoryMediaSnapshotUpdateResponse::applied)
                    .filter(result -> result.updatedCount() == 0)
                    .map(MemoryMediaSnapshotUpdateResponse::mediaId)
                    .toList();
            List<String> staleMediaIds = results.stream()
                    .filter(MemoryMediaSnapshotUpdateResponse::stale)
                    .map(MemoryMediaSnapshotUpdateResponse::mediaId)
                    .toList();
            return new MemoryMediaSnapshotApplyResponse<>(
                    snapshots.size(),
                    appliedCount,
                    staleCount,
                    totalUpdatedCount,
                    lastAppliedSequence,
                    unmatchedMediaIds,
                    staleMediaIds,
                    results);
        });
    }

    public Uni<Void> delete(String id) {
        return delete(id, null);
    }

    public Uni<Void> delete(String id, String callerId) {
        return Uni.createFrom().item(() -> {
            MemoryRecord existing = repository.findById(id);
            if (existing != null && !MemoryAccessPolicy.canModify(existing.ownerId(), callerId)) {
                throw new ForbiddenException("Only the memory owner can delete the memory");
            }
            if (!repository.deleteById(id)) {
                throw new NotFoundException("Memory not found: " + id);
            }
            return null;
        });
    }

    private void seed() {
        MemorySeedData.records(Instant.now()).forEach(this::addSeed);
    }

    private void addSeed(MemoryRecord memory) {
        repository.save(memory);
        recordAnchorHistory(memory, memory.ownerId(), "seed", memory.createdAt());
    }

    private MemoryResponse toResponse(MemoryRecord memory, GeoPoint origin) {
        double distance = distanceMeters(origin.latitude(), origin.longitude(),
                memory.position().latitude(), memory.position().longitude());
        double bearing = bearingDegrees(origin.latitude(), origin.longitude(),
                memory.position().latitude(), memory.position().longitude());
        return new MemoryResponse(
                memory.id(),
                memory.ownerId(),
                memory.mediaId(),
                memory.mediaStatus(),
                memory.moderationStatus(),
                memoryAttachable(memory),
                publicMemoryEligible(memory),
                memory.mediaUrl(),
                memory.thumbnailUrl(),
                memory.caption(),
                memory.position(),
                memory.headingDegrees(),
                memory.compassDegrees(),
                anchor(memory),
                memory.visibility(),
                memory.tags(),
                memory.placeId(),
                memory.frameStyle(),
                memory.mediaContentType(),
                memory.mediaDurationMillis(),
                memory.capturedAt(),
                memory.createdAt(),
                round2(distance),
                round2(bearing));
    }

    private MiniMapDot toDot(MemoryRecord memory, GeoPoint origin, double radiusMeters) {
        double distance = distanceMeters(origin.latitude(), origin.longitude(),
                memory.position().latitude(), memory.position().longitude());
        double bearing = bearingDegrees(origin.latitude(), origin.longitude(),
                memory.position().latitude(), memory.position().longitude());
        var offset = relativeOffset(distance, bearing, radiusMeters);
        return new MiniMapDot(
                memory.id(),
                memory.ownerId(),
                memory.mediaId(),
                memory.mediaStatus(),
                memory.moderationStatus(),
                memoryAttachable(memory),
                publicMemoryEligible(memory),
                memory.thumbnailUrl(),
                anchor(memory),
                memory.position(),
                round2(distance),
                round2(bearing),
                offset.x(),
                offset.y(),
                memory.capturedAt(),
                memory.frameStyle(),
                memory.mediaContentType(),
                memory.mediaDurationMillis());
    }

    private MemoryMinimapDot toMinimapDot(MemoryRecord memory, GeoPoint origin, double orientation, double radiusMeters) {
        double distance = distanceMeters(origin.latitude(), origin.longitude(),
                memory.position().latitude(), memory.position().longitude());
        double bearing = bearingDegrees(origin.latitude(), origin.longitude(),
                memory.position().latitude(), memory.position().longitude());
        double relativeBearing = relativeBearingDegrees(bearing, orientation);
        var offset = relativeOffsetFromOrientation(distance, bearing, orientation, radiusMeters);
        return new MemoryMinimapDot(
                memory.id(),
                memory.ownerId(),
                memory.mediaId(),
                memory.mediaStatus(),
                memory.moderationStatus(),
                memoryAttachable(memory),
                publicMemoryEligible(memory),
                memory.mediaUrl(),
                memory.thumbnailUrl(),
                memory.caption(),
                memory.position(),
                memory.headingDegrees(),
                memory.compassDegrees(),
                anchor(memory),
                memory.tags(),
                memory.placeId(),
                round2(distance),
                distanceRatio(distance, radiusMeters),
                distanceRatio(distance, radiusMeters) >= MINIMAP_PERIMETER_DISTANCE_RATIO,
                round2(bearing),
                relativeBearing,
                offset.x(),
                offset.y(),
                altitudeDeltaMeters(origin.altitudeMeters(), memory.position().altitudeMeters()),
                memory.capturedAt(),
                memory.frameStyle());
    }

    private void validateCreate(MemoryCreateRequest request) {
        if (request == null) {
            throw new BadRequestException("Request body is required");
        }
        requireText(request.ownerId(), "ownerId");
        if (request.position() == null) {
            throw new BadRequestException("position is required");
        }
        validatedPosition(request.position());
        normalizeVisibility(request.visibility());
        MemoryFrameStyle.normalize(request.frameStyle());
    }

    private MemoryMediaReference mediaFor(MemoryCreateRequest request, String ownerId, String visibility) {
        String mediaId = optionalTrim(request.mediaId(), null);
        if (mediaId == null) {
            String mediaUrl = requireText(request.mediaUrl(), "mediaUrl");
            return new MemoryMediaReference(
                    null,
                    ownerId,
                    mediaUrl,
                    optionalTrim(request.thumbnailUrl(), mediaUrl),
                    "external",
                    "unverified",
                    "external");
        }

        MemoryMediaReference media = mediaResolver.resolve(mediaId);
        if (media == null) {
            throw new NotFoundException("Media not found: " + mediaId);
        }
        if (!media.ownerId().equals(ownerId)) {
            throw new ForbiddenException("Media owner mismatch");
        }
        if (!"active".equals(media.status())) {
            throw new BadRequestException("media must be active");
        }
        if (!MEMORY_MEDIA_PURPOSES.contains(media.purpose())) {
            throw new BadRequestException("media purpose must be memory_photo or anchor_media");
        }
        if ("public".equals(visibility) && !"approved".equals(media.moderationStatus())) {
            throw new BadRequestException("public memory media must be approved");
        }
        return media;
    }

    private GeoPoint validatedPosition(GeoPoint position) {
        validateLatLng(position.latitude(), position.longitude());
        return position;
    }

    private MemoryMediaSnapshotUpdateResponse applyMediaSnapshot(NormalizedMediaSnapshot snapshot) {
        Long sequence = snapshot.sequence();
        Long previousSequence = null;
        if (sequence != null) {
            MemoryMediaSnapshotProgressRecord progress = repository.findMediaSnapshotProgress(snapshot.mediaId());
            previousSequence = progress == null ? null : progress.lastSequence();
            if (previousSequence != null && sequence < previousSequence) {
                return skippedMediaSnapshot(snapshot.mediaId(), sequence, previousSequence, true);
            }
            if (previousSequence != null && sequence.equals(previousSequence)) {
                return skippedMediaSnapshot(snapshot.mediaId(), sequence, previousSequence, false);
            }
        }

        MemoryMediaSnapshotUpdateResponse response = applyMediaSnapshot(
                snapshot.mediaId(),
                snapshot.mediaStatus(),
                snapshot.moderationStatus(),
                sequence,
                previousSequence,
                true,
                false);
        if (sequence != null) {
            repository.saveMediaSnapshotProgress(new MemoryMediaSnapshotProgressRecord(
                    snapshot.mediaId(),
                    sequence,
                    Instant.now()));
        }
        return response;
    }

    private MemoryMediaSnapshotUpdateResponse applyMediaSnapshot(
            String mediaId,
            String mediaStatus,
            String moderationStatus) {
        return applyMediaSnapshot(mediaId, mediaStatus, moderationStatus, null, null, true, false);
    }

    private MemoryMediaSnapshotUpdateResponse applyMediaSnapshot(
            String mediaId,
            String mediaStatus,
            String moderationStatus,
            Long sequence,
            Long previousSequence,
            boolean applied,
            boolean stale) {
        List<MemoryRecord> updated = repository.findByMediaId(mediaId).stream()
                .map(memory -> memory.withMediaSnapshot(mediaStatus, moderationStatus))
                .peek(repository::save)
                .toList();
        List<MemoryResponse> memories = updated.stream()
                .sorted(Comparator.comparing(MemoryRecord::capturedAt).reversed())
                .map(memory -> toResponse(memory, memory.position()))
                .toList();
        return new MemoryMediaSnapshotUpdateResponse(
                mediaId,
                sequence,
                previousSequence,
                applied,
                stale,
                memories.size(),
                memories);
    }

    private MemoryMediaSnapshotUpdateResponse skippedMediaSnapshot(
            String mediaId,
            Long sequence,
            Long previousSequence,
            boolean stale) {
        return new MemoryMediaSnapshotUpdateResponse(
                mediaId,
                sequence,
                previousSequence,
                false,
                stale,
                0,
                List.of());
    }

    private List<GeoPoint> positionsOf(List<MemoryRecord> memories) {
        return memories.stream().map(MemoryRecord::position).toList();
    }

    /** Rejects incomplete or unknown policy results rather than returning a partially checked listing. */
    private List<MemoryRecord> spatiallyPermitted(List<MemoryRecord> memories, List<String> outcomes) {
        if (outcomes == null || outcomes.size() != memories.size()
                || outcomes.stream().anyMatch(outcome -> outcome == null
                        || !Set.of("ALLOWED", "CAUTION", "RESTRICTED", "PROHIBITED", "EMERGENCY_LOCKDOWN")
                                .contains(outcome))) {
            throw new jakarta.ws.rs.WebApplicationException("Spatial safety returned an incomplete decision set", 503);
        }
        List<MemoryRecord> permitted = new java.util.ArrayList<>();
        for (int index = 0; index < memories.size(); index++) {
            String outcome = outcomes.get(index);
            if ("ALLOWED".equals(outcome) || "CAUTION".equals(outcome)) {
                permitted.add(memories.get(index));
            }
        }
        return List.copyOf(permitted);
    }

    /**
     * Memories the caller may read from the listing surfaces (feed, nearby, minimap). Unless on-site viewing is
     * enforced for this caller that is every public memory passing {@code filter}, as before. When enforced it is the
     * caller's own memories plus other people's that are shared with them and within reach of the reported position;
     * the social lookup then runs once for the owners that remain.
     *
     * <p>{@code bounds}, when given, must contain everything the caller will finally keep (the callers cut the
     * result by exact distance afterwards), so the store reads only that area instead of every memory and only
     * those positions are sent to the spatial safety check. Null reads everything (the global feed).
     */
    private List<MemoryRecord> readable(
            String viewerId,
            Predicate<MemoryRecord> filter,
            Predicate<MemoryRecord> reach,
            GeoBounds bounds) {
        return readable(
                bounds == null ? repository.findAll() : repository.findWithin(bounds), viewerId, filter, reach);
    }

    /** The same rules applied to candidates the caller already read from the store. */
    private List<MemoryRecord> readable(
            List<MemoryRecord> stored,
            String viewerId,
            Predicate<MemoryRecord> filter,
            Predicate<MemoryRecord> reach) {
        if (!onSite.appliesTo(viewerId)) {
            return stored.stream().filter(this::publicVisible).filter(filter).toList();
        }
        List<MemoryRecord> reachable = stored.stream().filter(filter).filter(reach).toList();
        Set<String> owners = reachable.stream()
                .map(MemoryRecord::ownerId)
                .filter(ownerId -> !ownerId.equals(viewerId))
                .collect(Collectors.toSet());
        Map<String, MemoryRelationship> relationships = audience.relationshipsOf(viewerId, owners);
        return reachable.stream().filter(memory -> viewableBy(memory, viewerId, relationships)).toList();
    }

    /** The viewer's relationship to one owner; empty for anonymous callers and for the owner themself. */
    private Map<String, MemoryRelationship> relationshipsTo(String viewerId, String ownerId) {
        if (viewerId == null || viewerId.equals(ownerId)) {
            return Map.of();
        }
        return audience.relationshipsOf(viewerId, Set.of(ownerId));
    }

    private boolean viewableBy(MemoryRecord memory, String viewerId, Map<String, MemoryRelationship> relationships) {
        return MemoryAccessPolicy.canView(
                memory.ownerId(),
                viewerId,
                publicVisible(memory),
                friendsVisible(memory),
                relationships.get(memory.ownerId()));
    }

    private boolean friendsVisible(MemoryRecord memory) {
        return "friends".equals(memory.visibility())
                && (memory.mediaId() == null || publicMemoryEligible(memory));
    }

    private boolean publicVisible(MemoryRecord memory) {
        return "public".equals(memory.visibility())
                && (memory.mediaId() == null || publicMemoryEligible(memory));
    }

    private boolean memoryAttachable(MemoryRecord memory) {
        return memory.mediaId() != null && "active".equals(memory.mediaStatus());
    }

    private boolean publicMemoryEligible(MemoryRecord memory) {
        return memoryAttachable(memory) && "approved".equals(memory.moderationStatus());
    }

    private String normalizeVisibility(String value) {
        return optionalChoice(value, "public", VISIBILITIES, "visibility", "visibility must be public, friends, or private");
    }

    private String anchorType(String value) {
        return optionalChoice(value, "geo", ANCHOR_TYPES, "anchorType", "anchorType must be geo, visual, or hybrid");
    }

    private Double pitchDegrees(Double value) {
        return normalizeOptionalBoundedDouble(value, -90.0, 90.0, "pitchDegrees");
    }

    private Double rollDegrees(Double value) {
        return normalizeOptionalBoundedDouble(value, -180.0, 180.0, "rollDegrees");
    }

    private Double gpsAccuracyMeters(Double value) {
        return normalizeOptionalBoundedDouble(value, 0.1, MAX_GPS_ACCURACY_METERS, "gpsAccuracyMeters");
    }

    private Double altitudeAccuracyMeters(Double value) {
        return normalizeOptionalBoundedDouble(value, 0.1, MAX_GPS_ACCURACY_METERS, "altitudeAccuracyMeters");
    }

    private Double headingSpreadDegrees(Double value) {
        return normalizeOptionalBoundedDouble(value, 0.0, 360.0, "headingSpreadDegrees");
    }

    private MemoryAnchor anchor(MemoryRecord memory) {
        List<MemoryAnchorHistoryRecord> history = repository.anchorHistory(memory.id());
        MemoryAnchorHistoryRecord latest = history.isEmpty() ? null : history.getLast();
        if (latest == null) {
            return anchor(memory, 0, "unknown", memory.createdAt());
        }
        return anchor(memory, latest.revision(), latest.source(), latest.recordedAt());
    }

    private MemoryAnchor anchor(MemoryRecord memory, int revision, String source, Instant updatedAt) {
        MemoryAnchorConfidence confidence = anchorConfidence(memory);
        return new MemoryAnchor(
                memory.anchorType(),
                confidence.level(),
                !"low".equals(confidence.level()),
                revision,
                source,
                updatedAt,
                memory.position(),
                memory.headingDegrees(),
                memory.compassDegrees(),
                memory.pitchDegrees(),
                memory.rollDegrees(),
                memory.gpsAccuracyMeters(),
                confidence,
                memory.altitudeAccuracyMeters(),
                memory.headingSpreadDegrees());
    }

    private void recordAnchorHistory(MemoryRecord memory, String actorUserId, String source, Instant recordedAt) {
        // The store refuses a revision that is already taken, so two concurrent refinements never share a number:
        // the one that lost takes the next free revision.
        for (int attempt = 0; attempt < MAX_ANCHOR_REVISION_ATTEMPTS; attempt++) {
            int revision = repository.anchorHistory(memory.id()).stream()
                    .mapToInt(MemoryAnchorHistoryRecord::revision)
                    .max()
                    .orElse(0) + 1;
            boolean saved = repository.saveAnchorHistory(new MemoryAnchorHistoryRecord(
                    "memory_anchor_event_" + UUID.randomUUID(),
                    memory.id(),
                    revision,
                    actorUserId,
                    source,
                    anchor(memory, revision, source, recordedAt),
                    recordedAt));
            if (saved) {
                return;
            }
        }
        throw new WebApplicationException("The anchor is being updated by another request; try again.", 409);
    }

    private MemoryAnchorHistoryEntry toHistoryEntry(MemoryAnchorHistoryRecord event) {
        return new MemoryAnchorHistoryEntry(
                event.eventId(),
                event.memoryId(),
                event.revision(),
                event.actorUserId(),
                event.source(),
                event.anchor(),
                event.recordedAt());
    }

    private MemoryAnchorConfidence anchorConfidence(MemoryRecord memory) {
        AnchorConfidence confidence = AnchorConfidencePolicy.evaluate(
                memory.anchorType(),
                memory.position().altitudeMeters() != null,
                memory.headingDegrees(),
                memory.compassDegrees(),
                memory.pitchDegrees(),
                memory.rollDegrees(),
                memory.gpsAccuracyMeters(),
                memory.altitudeAccuracyMeters(),
                memory.headingSpreadDegrees());
        return new MemoryAnchorConfidence(
                confidence.score(),
                confidence.level(),
                confidence.reasons(),
                confidence.recommendedActions());
    }

    private List<String> normalizeTags(List<String> tags) {
        return normalizeUniqueStrings(tags);
    }

    private double normalizeRadius(Double radiusMeters) {
        return normalizePositiveDouble(radiusMeters, DEFAULT_MINIMAP_RADIUS_METERS, MAX_RADIUS_METERS, "radiusMeters");
    }

    private int normalizeMinimapLimit(Integer limit) {
        return normalizeBoundedInt(limit, DEFAULT_MINIMAP_RESULT_LIMIT, 1, MAX_MINIMAP_RESULT_LIMIT, "limit");
    }


}
