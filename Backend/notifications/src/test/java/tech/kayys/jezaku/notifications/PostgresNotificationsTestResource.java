package tech.kayys.jezaku.notifications;

import io.quarkus.test.common.QuarkusTestResourceLifecycleManager;
import org.testcontainers.containers.PostgreSQLContainer;

import java.util.Map;

/**
 * Isolated real-PostgreSQL resource for the notification store integration test. The ordinary Quarkus test
 * profile stays datasource-free and keeps using the in-notification store.
 */
public class PostgresNotificationsTestResource implements QuarkusTestResourceLifecycleManager {
    private PostgreSQLContainer<?> postgres;

    @Override
    public Map<String, String> start() {
        postgres = new PostgreSQLContainer<>("postgres:16-alpine")
                .withDatabaseName("jezaku_notifications_test")
                .withUsername("jezaku_test")
                .withPassword("jezaku_test");
        postgres.start();
        return Map.of(
                "quarkus.datasource.active", "true",
                "quarkus.datasource.db-kind", "postgresql",
                "quarkus.datasource.username", postgres.getUsername(),
                "quarkus.datasource.password", postgres.getPassword(),
                "quarkus.datasource.jdbc.url", postgres.getJdbcUrl(),
                "quarkus.flyway.locations", "db/migration",
                "quarkus.flyway.migrate-at-start", "true");
    }

    @Override
    public void stop() {
        if (postgres != null) {
            postgres.stop();
        }
    }
}
