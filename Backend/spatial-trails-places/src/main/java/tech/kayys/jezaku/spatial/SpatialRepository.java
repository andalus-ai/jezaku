package tech.kayys.jezaku.spatial;

import java.util.Collection;
import java.util.List;
import java.util.Set;

/**
 * Storage for anchors, completed trails and saved trails. Reads are scoped in the store: anchors are filtered by what
 * the viewer may see, trails by their owner, and aggregates are computed store-side, so a request never scans other
 * users' data.
 *
 * <p>Visibility is enforced here, in one place: {@code public} anchors are visible to everyone; {@code friends} and
 * {@code private} anchors only to their owner. (This service has no friend graph, so {@code friends} fails closed.)
 */
interface SpatialRepository {
    void saveAnchor(AnchorRecord anchor);

    /** Anchors the viewer may see inside the box (ends inclusive). {@code viewerId} may be {@code null}: public only. */
    List<AnchorRecord> findVisibleAnchorsInBox(
            String viewerId, double minLatitude, double maxLatitude, double minLongitude, double maxLongitude);

    /** Anchors the viewer may see that belong to any of the places. */
    List<AnchorRecord> findVisibleAnchorsByPlaces(String viewerId, Collection<String> placeIds);

    void saveTrail(TrailRecord trail);

    TrailRecord findTrail(String trailId);

    /** The user's trails, most recently finished first, at most {@code limit}. */
    List<TrailRecord> findTrailsByUser(String userId, int limit);

    TrailStats trailStats(String userId);

    /** Deletes the user's trails and their saved marks; returns how many trails were removed. */
    int deleteTrailsByUser(String userId);

    /** Marks the trail saved for the user; saving twice is harmless. */
    void saveTrailMark(String userId, String trailId);

    void removeTrailMark(String userId, String trailId);

    Set<String> findSavedTrailIds(String userId);

    /** The user's saved trails, most recently finished first. */
    List<TrailRecord> findSavedTrails(String userId);

    /** The user's own trails that include any of the stops, most recently finished first, at most {@code limit}. */
    List<TrailRecord> findUserTrailsTouching(String userId, Collection<String> stopIds, int limit);

    /** How many trails of any user include any of the stops (a count only, no identities). */
    int countTrailsTouching(Collection<String> stopIds);
}
