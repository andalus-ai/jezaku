package tech.kayys.jezaku.journeys;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class InMemoryJourneyRepositoryTest {
    private static final Instant NOW = Instant.parse("2026-05-30T00:00:00Z");

    private static SessionRecord session(String id, String user, Instant startedAt) {
        return new SessionRecord(id, "journey_x", user, "active", Map.of(), startedAt, startedAt, null);
    }

    @Test
    void checkpointsAreRecordedOnceAndKeepTheirFirstTime() {
        InMemoryJourneyRepository repository = new InMemoryJourneyRepository();
        repository.saveSession(session("s1", "u1", NOW));

        assertTrue(repository.saveCheckpointCompletion("s1", "c1", NOW.plusSeconds(10)));
        assertFalse(repository.saveCheckpointCompletion("s1", "c1", NOW.plusSeconds(99)));
        assertTrue(repository.saveCheckpointCompletion("s1", "c2", NOW.plusSeconds(20)));
        assertFalse(repository.saveCheckpointCompletion("missing", "c1", NOW));

        assertEquals(Map.of("c1", NOW.plusSeconds(10), "c2", NOW.plusSeconds(20)),
                repository.findSession("s1").completedCheckpoints());
    }

    @Test
    void onlyAnActiveSessionCanBeUpdatedAndCompletionTimeIsKept() {
        InMemoryJourneyRepository repository = new InMemoryJourneyRepository();
        repository.saveSession(session("s1", "u1", NOW));

        assertTrue(repository.updateActiveSession("s1", "active", NOW.plusSeconds(5), null));
        assertNull(repository.findSession("s1").completedAt());
        assertTrue(repository.updateActiveSession("s1", "completed", NOW.plusSeconds(9), NOW.plusSeconds(9)));
        // Finished: neither abandoning nor completing again changes anything.
        assertFalse(repository.updateActiveSession("s1", "abandoned", NOW.plusSeconds(20), null));
        assertFalse(repository.updateActiveSession("nope", "abandoned", NOW, null));

        SessionRecord read = repository.findSession("s1");
        assertEquals("completed", read.status());
        assertEquals(NOW.plusSeconds(9), read.completedAt());
        assertEquals(NOW.plusSeconds(9), read.updatedAt());
    }

    @Test
    void sessionsAreListedNewestFirstPerUserAndBadgesAreAwardedOnce() {
        InMemoryJourneyRepository repository = new InMemoryJourneyRepository();
        repository.saveSession(session("old", "u1", NOW));
        repository.saveSession(session("new", "u1", NOW.plusSeconds(60)));
        repository.saveSession(session("other", "u2", NOW));

        assertEquals(List.of("new", "old"),
                repository.findSessionsByUser("u1").stream().map(SessionRecord::sessionId).toList());

        BadgeRecord first = new BadgeRecord("u1", "badge_a", "A", "journey_x", NOW);
        assertTrue(repository.saveBadgeIfAbsent(first));
        assertFalse(repository.saveBadgeIfAbsent(new BadgeRecord("u1", "badge_a", "A2", "journey_y", NOW)));
        assertEquals(first, repository.findBadge("u1", "badge_a"));
        assertNull(repository.findBadge("u2", "badge_a"));
        assertEquals(List.of(first), repository.findBadgesByUser("u1"));
    }
}
