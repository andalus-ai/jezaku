package tech.kayys.jezaku.journeys;

import java.time.Instant;

/** A badge a user earned by completing a journey. */
record BadgeRecord(
        String userId,
        String badgeId,
        String title,
        String journeyId,
        Instant awardedAt) {
}
