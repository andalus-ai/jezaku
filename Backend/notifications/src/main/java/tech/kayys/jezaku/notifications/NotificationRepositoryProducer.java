package tech.kayys.jezaku.notifications;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where notifications live. The store follows the datasource: with
 * {@code quarkus.datasource.active=true} (production, behind {@code JEZAKU_NOTIFICATIONS_DB_ENABLED}) inboxes,
 * devices, preferences and delivery history are kept in PostgreSQL; otherwise they stay in process memory, as in
 * local development and the default tests.
 */
@ApplicationScoped
class NotificationRepositoryProducer {
    @Produces
    @ApplicationScoped
    NotificationRepository notificationRepository(
            InMemoryNotificationRepository inMemory,
            JdbcNotificationRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
