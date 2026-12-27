package tech.kayys.jezaku.safety;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;

import java.util.Optional;

/** Demo rows must reach the in-memory store only, never a real database. */
class SafetyServiceSeedingTest {
    private static InMemorySafetyRepository start(Optional<Boolean> seedDemoData, boolean databaseActive) {
        InMemorySafetyRepository repository = new InMemorySafetyRepository();
        SafetyService service = new SafetyService();
        service.repository = repository;
        service.seedDemoData = seedDemoData;
        service.databaseActive = databaseActive;
        service.initialize();
        return repository;
    }

    @Test
    void seedsTheInMemoryStoreByDefault() {
        InMemorySafetyRepository repository = start(Optional.empty(), false);

        assertFalse(repository.findAllReports().isEmpty());
        assertFalse(repository.findAllZones().isEmpty());
    }

    @Test
    void doesNotSeedWhenTheDatabaseIsActiveAndNothingSaysOtherwise() {
        InMemorySafetyRepository repository = start(Optional.empty(), true);

        assertTrue(repository.findAllReports().isEmpty());
        assertTrue(repository.findAllZones().isEmpty());
    }

    @Test
    void explicitSettingOverridesTheDefault() {
        assertFalse(start(Optional.of(true), true).findAllReports().isEmpty());
        assertTrue(start(Optional.of(false), false).findAllReports().isEmpty());
    }
}
