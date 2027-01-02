package tech.kayys.jezaku.identity;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where accounts and sessions live. The store follows the datasource: in production the datasource is active
 * (it is only switched off for dev and tests in {@code application.properties}) and accounts, sessions, guardian links
 * and trusted devices are kept in PostgreSQL; with {@code quarkus.datasource.active=false} they stay in process memory.
 * The default is {@code true}, matching Quarkus, so a production deployment can never fall back to memory by leaving
 * the property out.
 */
@ApplicationScoped
class IdentityRepositoryProducer {
    @Produces
    @ApplicationScoped
    IdentityRepository identityRepository(
            InMemoryIdentityRepository inMemory,
            JdbcIdentityRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "true") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
