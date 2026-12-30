package tech.kayys.jezaku.discovery;

import java.time.Instant;
import java.util.Map;

/**
 * Storage for the signals users send about discovered items (viewed, saved, hidden, dismissed). The discovery catalog
 * itself is not stored here. Setting feedback is one atomic upsert, so concurrent requests from one user cannot create
 * duplicates or lose the original creation time.
 */
interface DiscoveryRepository {
    /** Sets the user's action on the target (replacing an earlier one) and returns the stored record. */
    FeedbackRecord upsertFeedback(String userId, String targetType, String targetId, String action, Instant now);

    FeedbackRecord findFeedback(String userId, String targetType, String targetId);

    /**
     * All of the user's actions at once, keyed by {@code targetType + "|" + targetId}, so ranking a result list needs one
     * read instead of one per item.
     */
    Map<String, String> findActionsByUser(String userId);

    /** The key used by {@link #findActionsByUser(String)}. */
    static String actionKey(String targetType, String targetId) {
        return targetType + "|" + targetId;
    }
}
