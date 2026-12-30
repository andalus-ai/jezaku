package tech.kayys.jezaku.discovery;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

class InMemoryDiscoveryRepositoryTest {
    private static final Instant NOW = Instant.parse("2026-05-30T00:00:00Z");

    @Test
    void feedbackReplacesTheActionAndKeepsTheCreationTime() {
        InMemoryDiscoveryRepository repository = new InMemoryDiscoveryRepository();

        FeedbackRecord first = repository.upsertFeedback("u1", "memory", "m1", "viewed", NOW);
        FeedbackRecord second = repository.upsertFeedback("u1", "memory", "m1", "saved", NOW.plusSeconds(30));

        assertEquals(new FeedbackRecord("u1", "memory", "m1", "viewed", NOW, NOW), first);
        assertEquals(new FeedbackRecord("u1", "memory", "m1", "saved", NOW, NOW.plusSeconds(30)), second);
        assertEquals(second, repository.findFeedback("u1", "memory", "m1"));
        assertNull(repository.findFeedback("u2", "memory", "m1"));
    }

    @Test
    void actionsAreListedPerUserKeyedByTarget() {
        InMemoryDiscoveryRepository repository = new InMemoryDiscoveryRepository();
        repository.upsertFeedback("u1", "memory", "m1", "saved", NOW);
        repository.upsertFeedback("u1", "event", "e1", "hidden", NOW);
        repository.upsertFeedback("u2", "memory", "m1", "dismissed", NOW);

        assertEquals(Map.of("memory|m1", "saved", "event|e1", "hidden"), repository.findActionsByUser("u1"));
        assertEquals(Map.of(), repository.findActionsByUser("nobody"));
    }
}
