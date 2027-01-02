package tech.kayys.jezaku.spatial;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Typed;

import java.util.Collection;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** In-process store for local development and the default tests; operations are synchronized. */
@ApplicationScoped
@Typed(InMemorySpatialRepository.class)
public class InMemorySpatialRepository implements SpatialRepository {
    private static final Comparator<TrailRecord> NEWEST_FIRST =
            Comparator.comparing(TrailRecord::finishedAt).reversed().thenComparing(TrailRecord::id);

    private final Map<String, AnchorRecord> anchors = new HashMap<>();
    private final Map<String, TrailRecord> trails = new HashMap<>();
    private final Map<String, Set<String>> savedByUser = new HashMap<>();

    @Override
    public synchronized void saveAnchor(AnchorRecord anchor) {
        anchors.put(anchor.id(), anchor);
    }

    @Override
    public synchronized List<AnchorRecord> findVisibleAnchorsInBox(
            String viewerId, double minLatitude, double maxLatitude, double minLongitude, double maxLongitude) {
        return anchors.values().stream()
                .filter(anchor -> visibleTo(anchor, viewerId))
                .filter(anchor -> anchor.position().latitude() >= minLatitude
                        && anchor.position().latitude() <= maxLatitude
                        && anchor.position().longitude() >= minLongitude
                        && anchor.position().longitude() <= maxLongitude)
                .sorted(Comparator.comparing(AnchorRecord::id))
                .toList();
    }

    @Override
    public synchronized List<AnchorRecord> findVisibleAnchorsByPlaces(String viewerId, Collection<String> placeIds) {
        return anchors.values().stream()
                .filter(anchor -> anchor.placeId() != null && placeIds.contains(anchor.placeId()))
                .filter(anchor -> visibleTo(anchor, viewerId))
                .sorted(Comparator.comparing(AnchorRecord::id))
                .toList();
    }

    @Override
    public synchronized void saveTrail(TrailRecord trail) {
        trails.put(trail.id(), trail);
    }

    @Override
    public synchronized TrailRecord findTrail(String trailId) {
        return trails.get(trailId);
    }

    @Override
    public synchronized List<TrailRecord> findTrailsByUser(String userId, int limit) {
        return userTrails(userId).stream().limit(Math.max(limit, 0)).toList();
    }

    @Override
    public synchronized TrailStats trailStats(String userId) {
        List<TrailRecord> userTrails = userTrails(userId);
        int stops = 0;
        long elapsed = 0;
        TrailRecord fastest = null;
        Map<String, Integer> sources = new LinkedHashMap<>();
        for (TrailRecord trail : userTrails) {
            stops += trail.memoryIds().size();
            elapsed += trail.elapsedSeconds();
            sources.merge(trail.source(), 1, Integer::sum);
            // Ties go to the most recently finished trail (the list is newest first), then to the lower id.
            if (fastest == null || trail.elapsedSeconds() < fastest.elapsedSeconds()) {
                fastest = trail;
            }
        }
        return new TrailStats(userTrails.size(), stops, elapsed,
                fastest == null ? null : fastest.id(),
                userTrails.isEmpty() ? null : userTrails.get(0).id(),
                sources);
    }

    @Override
    public synchronized int deleteTrailsByUser(String userId) {
        Set<String> ids = new HashSet<>();
        trails.values().removeIf(trail -> {
            boolean mine = trail.userId().equals(userId);
            if (mine) {
                ids.add(trail.id());
            }
            return mine;
        });
        savedByUser.remove(userId);
        return ids.size();
    }

    @Override
    public synchronized void saveTrailMark(String userId, String trailId) {
        savedByUser.computeIfAbsent(userId, ignored -> new HashSet<>()).add(trailId);
    }

    @Override
    public synchronized void removeTrailMark(String userId, String trailId) {
        Set<String> saved = savedByUser.get(userId);
        if (saved != null) {
            saved.remove(trailId);
            if (saved.isEmpty()) {
                savedByUser.remove(userId);
            }
        }
    }

    @Override
    public synchronized Set<String> findSavedTrailIds(String userId) {
        return Set.copyOf(savedByUser.getOrDefault(userId, Set.of()));
    }

    @Override
    public synchronized List<TrailRecord> findSavedTrails(String userId) {
        Set<String> saved = savedByUser.getOrDefault(userId, Set.of());
        return userTrails(userId).stream().filter(trail -> saved.contains(trail.id())).toList();
    }

    @Override
    public synchronized List<TrailRecord> findUserTrailsTouching(String userId, Collection<String> stopIds, int limit) {
        return userTrails(userId).stream()
                .filter(trail -> trail.memoryIds().stream().anyMatch(stopIds::contains))
                .limit(Math.max(limit, 0))
                .toList();
    }

    @Override
    public synchronized int countTrailsTouching(Collection<String> stopIds) {
        return (int) trails.values().stream()
                .filter(trail -> trail.memoryIds().stream().anyMatch(stopIds::contains))
                .count();
    }

    private List<TrailRecord> userTrails(String userId) {
        return trails.values().stream()
                .filter(trail -> trail.userId().equals(userId))
                .sorted(NEWEST_FIRST)
                .toList();
    }

    static boolean visibleTo(AnchorRecord anchor, String viewerId) {
        return "public".equals(anchor.visibility()) || (viewerId != null && viewerId.equals(anchor.ownerId()));
    }
}
