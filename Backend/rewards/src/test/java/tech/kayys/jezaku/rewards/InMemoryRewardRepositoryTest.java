package tech.kayys.jezaku.rewards;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class InMemoryRewardRepositoryTest {
    private static final Instant NOW = Instant.parse("2026-05-30T00:00:00Z");

    private static RewardEventRecord event(String id, String user, String source, int xp, Instant occurredAt) {
        return new RewardEventRecord(id, user, "memory_created", "memory", source, xp, occurredAt, occurredAt);
    }

    @Test
    void aSourceEventIsStoredOncePerUser() {
        InMemoryRewardRepository repository = new InMemoryRewardRepository();
        RewardEventRecord first = event("e1", "u1", "memory_1", 40, NOW);

        assertTrue(repository.saveEventIfAbsent(first));
        assertFalse(repository.saveEventIfAbsent(event("e2", "u1", "memory_1", 40, NOW.plusSeconds(5))));
        assertTrue(repository.saveEventIfAbsent(event("e3", "u2", "memory_1", 40, NOW)));

        assertEquals(first, repository.findEvent("u1", "memory_created", "memory", "memory_1"));
        assertNull(repository.findEvent("u1", "memory_created", "memory", "memory_2"));
        assertEquals(List.of(first), repository.findEventsByUser("u1"));
    }

    @Test
    void aBadgeIsAwardedOncePerUserAndListedNewestFirst() {
        InMemoryRewardRepository repository = new InMemoryRewardRepository();
        BadgeRecord older = new BadgeRecord("u1", "badge_a", "A", "a", "memory", NOW);
        BadgeRecord newer = new BadgeRecord("u1", "badge_b", "B", "b", "memory", NOW.plusSeconds(60));

        assertTrue(repository.saveBadgeIfAbsent(older));
        assertTrue(repository.saveBadgeIfAbsent(newer));
        assertFalse(repository.saveBadgeIfAbsent(new BadgeRecord("u1", "badge_a", "A2", "a", "memory", NOW)));

        assertEquals(List.of(newer, older), repository.findBadgesByUser("u1"));
        assertEquals(List.of(), repository.findBadgesByUser("u2"));
    }

    @Test
    void leaderboardRanksByXpThenUserIdWithinTheWindowAndLimit() {
        InMemoryRewardRepository repository = new InMemoryRewardRepository();
        repository.saveEventIfAbsent(event("e1", "bob", "m1", 40, NOW));
        repository.saveEventIfAbsent(event("e2", "alice", "m1", 40, NOW));
        repository.saveEventIfAbsent(event("e3", "carol", "m1", 120, NOW.minusSeconds(3_600)));
        repository.saveEventIfAbsent(event("e4", "dave", "m1", 10, NOW.minusSeconds(86_400 * 30L)));

        assertEquals(List.of("carol", "alice", "bob", "dave"),
                repository.topUsersByXp(null, 10).stream().map(RewardUserXp::userId).toList());
        assertEquals(List.of("carol", "alice"),
                repository.topUsersByXp(null, 2).stream().map(RewardUserXp::userId).toList());
        // The window starts at carol's event, so dave's month-old event is out.
        assertEquals(List.of("carol", "alice", "bob"),
                repository.topUsersByXp(NOW.minusSeconds(3_600), 10).stream().map(RewardUserXp::userId).toList());
    }
}
