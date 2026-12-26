package tech.kayys.jezaku.safety;

import static org.junit.jupiter.api.Assertions.assertSame;

import org.junit.jupiter.api.Test;

class SafetyRepositoryProducerTest {
    private final InMemorySafetyRepository inMemory = new InMemorySafetyRepository();
    private final JdbcSafetyRepository jdbc = new JdbcSafetyRepository();
    private final SafetyRepositoryProducer producer = new SafetyRepositoryProducer();

    @Test
    void activeDatasourceSelectsTheDatabaseStore() {
        assertSame(jdbc, producer.safetyRepository(inMemory, jdbc, true));
    }

    @Test
    void inactiveDatasourceSelectsTheInMemoryStore() {
        assertSame(inMemory, producer.safetyRepository(inMemory, jdbc, false));
    }
}
