package tech.kayys.jezaku.rewards;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;
import org.eclipse.microprofile.config.inject.ConfigProperty;

/**
 * Chooses where the XP ledger lives. The store follows the datasource: with {@code quarkus.datasource.active=true}
 * (production, behind {@code JEZAKU_REWARDS_DB_ENABLED}) XP events and badges are kept in PostgreSQL; otherwise they
 * stay in process memory, as in local development and the default tests.
 */
@ApplicationScoped
class RewardRepositoryProducer {
    @Produces
    @ApplicationScoped
    RewardRepository rewardRepository(
            InMemoryRewardRepository inMemory,
            JdbcRewardRepository jdbc,
            @ConfigProperty(name = "quarkus.datasource.active", defaultValue = "false") boolean databaseActive) {
        return databaseActive ? jdbc : inMemory;
    }
}
