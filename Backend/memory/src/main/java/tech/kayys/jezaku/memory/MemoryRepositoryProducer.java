package tech.kayys.jezaku.memory;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where memories live. The store follows the datasource: with {@code quarkus.datasource.active=true}
 * (production, behind {@code JEZAKU_MEMORY_DB_ENABLED}) memories are kept in PostgreSQL; otherwise they stay in
 * process memory, as in local development and the default tests. One switch avoids a state where the database
 * is configured but memories are still lost on restart, or the other way around.
 */
@ApplicationScoped
class MemoryRepositoryProducer {
    @Produces
    @ApplicationScoped
    MemoryRepository memoryRepository(
            InMemoryMemoryRepository inMemory,
            JdbcMemoryRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
