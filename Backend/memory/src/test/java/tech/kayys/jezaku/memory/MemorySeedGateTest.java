package tech.kayys.jezaku.memory;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;

/** Demo memories are an in-memory convenience; they must be switchable off for a real store. */
class MemorySeedGateTest {
    private static InMemoryMemoryRepository repositoryAfterStarting(Boolean seedDemoData) {
        InMemoryMemoryRepository repository = new InMemoryMemoryRepository();
        if (seedDemoData == null) {
            new MemoryService(
                    repository, new SeedMemoryMediaResolver(), MemoryAudience.disabled(), MemoryOnSiteRule.off());
        } else {
            new MemoryService(
                    repository,
                    new SeedMemoryMediaResolver(),
                    MemoryAudience.disabled(),
                    MemoryOnSiteRule.off(),
                    MemorySpatialSafety.allowAll(),
                    seedDemoData);
        }
        return repository;
    }

    @Test
    void theExistingConstructorsStillSeed() {
        assertFalse(repositoryAfterStarting(null).findAll().isEmpty());
        assertFalse(repositoryAfterStarting(true).findAll().isEmpty());
    }

    @Test
    void seedingCanBeSwitchedOff() {
        InMemoryMemoryRepository repository = repositoryAfterStarting(false);

        assertTrue(repository.findAll().isEmpty());
        assertTrue(repository.findById("memory_seed_courtyard") == null);
    }
}
