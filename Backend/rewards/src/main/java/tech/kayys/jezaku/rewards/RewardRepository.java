package tech.kayys.jezaku.rewards;

import java.time.Instant;
import java.util.List;

/**
 * Storage for the XP ledger and earned badges. Reads are scoped to one user or to the leaderboard, so a
 * database-backed store never has to hand the whole ledger to the service. Writes that must not happen twice
 * (a source event, a badge) are atomic "save if absent" operations.
 */
interface RewardRepository {
    /**
     * Stores the event unless the user already earned the same (action, source type, source id).
     *
     * @return {@code true} if it was stored, {@code false} if an equal source event already existed
     */
    boolean saveEventIfAbsent(RewardEventRecord event);

    RewardEventRecord findEvent(String userId, String action, String sourceType, String sourceId);

    List<RewardEventRecord> findEventsByUser(String userId);

    /**
     * Stores the badge unless the user already has it.
     *
     * @return {@code true} if the badge was newly awarded
     */
    boolean saveBadgeIfAbsent(BadgeRecord badge);

    /** The user's badges, newest first. */
    List<BadgeRecord> findBadgesByUser(String userId);

    /**
     * Users ranked by the XP of events that occurred at or after {@code since} ({@code null} for all time), highest
     * first and by user id on ties. Users without XP are left out.
     */
    List<RewardUserXp> topUsersByXp(Instant since, int limit);
}
