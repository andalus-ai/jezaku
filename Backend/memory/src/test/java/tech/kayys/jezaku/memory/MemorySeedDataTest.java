package tech.kayys.jezaku.memory;

import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.HashSet;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

class MemorySeedDataTest {
    private static final Instant NOW = Instant.parse("2026-12-11T00:00:00Z");

    @Test
    void seedsSixMemoriesWithUniqueIds() {
        List<MemoryRecord> records = MemorySeedData.records(NOW);

        assertEquals(6, records.size());
        assertEquals(
                records.size(),
                new HashSet<>(records.stream().map(MemoryRecord::id).toList()).size());
        assertTrue(records.stream().allMatch(record -> record.id().startsWith("memory_seed_")));
    }

    @Test
    void timestampsAreRelativeToTheSuppliedClockAndInThePast() {
        for (MemoryRecord record : MemorySeedData.records(NOW)) {
            assertTrue(record.capturedAt().isBefore(NOW), record.id() + " capturedAt");
            assertTrue(record.createdAt().isBefore(NOW), record.id() + " createdAt");
            assertTrue(!record.createdAt().isBefore(record.capturedAt()), record.id() + " created before captured");
        }
    }

    @Test
    void everySeedHasAPositionAndANonBlankOwner() {
        for (MemoryRecord record : MemorySeedData.records(NOW)) {
            assertTrue(record.position() != null, record.id());
            assertTrue(record.ownerId() != null && !record.ownerId().isBlank(), record.id());
        }
    }
}
