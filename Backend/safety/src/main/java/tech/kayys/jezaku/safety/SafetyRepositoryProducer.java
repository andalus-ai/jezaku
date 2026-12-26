package tech.kayys.jezaku.safety;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where reports, review events and safety zones live. The store follows the datasource, which the
 * safety service already needs for the spatial policy: with it active (production) they are kept in PostgreSQL;
 * with it off (local development and the default tests) they stay in process memory. One switch avoids a state
 * where the database is configured but reports are still lost on restart.
 */
@ApplicationScoped
class SafetyRepositoryProducer {
    @Produces
    @ApplicationScoped
    SafetyRepository safetyRepository(
            InMemorySafetyRepository inMemory,
            JdbcSafetyRepository jdbc,
            // Quarkus activates a configured datasource unless told otherwise, so the default is true.
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "true") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
