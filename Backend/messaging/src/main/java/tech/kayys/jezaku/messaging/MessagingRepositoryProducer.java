package tech.kayys.jezaku.messaging;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where messaging data lives. The store follows the datasource: with {@code quarkus.datasource.active=true}
 * (production, behind {@code JEZAKU_MESSAGING_DB_ENABLED}) threads, messages, read state, activity and the delivery
 * pipeline are kept in PostgreSQL; otherwise they stay in process memory, as in local development and the default
 * tests.
 */
@ApplicationScoped
class MessagingRepositoryProducer {
    @Produces
    @ApplicationScoped
    MessagingRepository messagingRepository(
            InMemoryMessagingRepository inMemory,
            JdbcMessagingRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
