package tech.kayys.jezaku.events;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where events live. The store follows the datasource: with {@code quarkus.datasource.active=true}
 * (production, behind {@code JEZAKU_EVENTS_DB_ENABLED}) events, RSVPs, check-ins, invitations and the activity log are
 * kept in PostgreSQL; otherwise they stay in process memory, as in local development and the default tests.
 */
@ApplicationScoped
class EventRepositoryProducer {
    @Produces
    @ApplicationScoped
    EventRepository eventRepository(
            InMemoryEventRepository inMemory,
            JdbcEventRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
