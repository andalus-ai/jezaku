package tech.kayys.jezaku.journeys;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where journey progress lives. The store follows the datasource: with
 * {@code quarkus.datasource.active=true} (production, behind {@code JEZAKU_JOURNEYS_DB_ENABLED}) sessions, completed
 * checkpoints and badges are kept in PostgreSQL; otherwise they stay in process memory, as in local development and
 * the default tests.
 */
@ApplicationScoped
class JourneyRepositoryProducer {
    @Produces
    @ApplicationScoped
    JourneyRepository journeyRepository(
            InMemoryJourneyRepository inMemory,
            JdbcJourneyRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
