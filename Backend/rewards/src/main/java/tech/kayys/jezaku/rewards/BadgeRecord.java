package tech.kayys.jezaku.rewards;

import java.time.Instant;

/** A badge a user has earned, with the catalog text as it was when it was awarded. */
record BadgeRecord(
        String userId,
        String badgeId,
        String title,
        String description,
        String category,
        Instant earnedAt) {
}
