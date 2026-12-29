package tech.kayys.jezaku.journeys;

import java.time.Instant;
import java.util.List;

/**
 * Storage for what users do with journeys: their sessions, the checkpoints they completed and the badges they earned.
 * The journey catalog itself is defined in code and is not stored here. Changes that two requests could make at once
 * (completing checkpoints, finishing or abandoning a session, awarding a badge) are separate atomic operations, so one
 * request cannot overwrite the other.
 */
interface JourneyRepository {
    void saveSession(SessionRecord session);

    /** The session with all checkpoints completed so far, or {@code null}. */
    SessionRecord findSession(String sessionId);

    /** The user's sessions, newest first. */
    List<SessionRecord> findSessionsByUser(String userId);

    /**
     * Records the checkpoint as completed unless it already was.
     *
     * @return {@code true} if it was newly recorded
     */
    boolean saveCheckpointCompletion(String sessionId, String checkpointId, Instant completedAt);

    /**
     * Sets status and update time of a session that is still {@code active}; {@code completedAt} is stored when it is
     * not {@code null} and left as it was otherwise.
     *
     * @return {@code false} if the session is not active any more (or does not exist) and nothing changed
     */
    boolean updateActiveSession(String sessionId, String status, Instant updatedAt, Instant completedAt);

    /**
     * Stores the badge unless the user already has it.
     *
     * @return {@code true} if the badge was newly awarded
     */
    boolean saveBadgeIfAbsent(BadgeRecord badge);

    BadgeRecord findBadge(String userId, String badgeId);

    /** The user's badges, newest first. */
    List<BadgeRecord> findBadgesByUser(String userId);
}
