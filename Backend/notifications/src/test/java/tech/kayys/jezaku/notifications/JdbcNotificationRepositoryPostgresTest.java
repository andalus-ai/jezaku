package tech.kayys.jezaku.notifications;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.notifications.NotificationDtos.NotificationPreferences;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Exercises the PostgreSQL notification store, its Flyway migration and the store selection against a real
 * database. Records written through the repository must read back unchanged.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresNotificationsTestResource.class, restrictToAnnotatedClass = true)
class JdbcNotificationRepositoryPostgresTest {
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);

    @Inject
    NotificationRepository repository;

    @Inject
    JdbcNotificationRepository jdbcRepository;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID();
    }

    private static NotificationRecord notification(String id, String userId, Map<String, String> metadata,
            Instant createdAt) {
        return new NotificationRecord(
                id, userId, "system", "Title " + id, "Body.", "/inbox", "info", List.of("in_app", "push"),
                List.of("in_app"), metadata, false, false, createdAt, null, null);
    }

    @Test
    void storeIsTheDatabaseStoreAndSeedDataIsNotWrittenToIt() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through
        // it must be visible to the JDBC store, which an in-memory store would not satisfy.
        String id = id("notification");
        repository.saveNotification(notification(id, "user_probe", Map.of(), NOW));

        assertEquals(id, jdbcRepository.findNotificationById(id).id());
        assertNull(jdbcRepository.findNotificationById("notification_seed_friend"));
        assertNull(jdbcRepository.findNotificationById("notification_seed_safety"));
        assertNull(jdbcRepository.findDeviceById("device_seed_current"));
    }

    @Test
    void notificationRoundTripsWithAndWithoutOptionalFields() {
        NotificationRecord full = new NotificationRecord(
                id("notification"), "user_a", "friend_request", "Hi", "Someone added you.", "/friends", "critical",
                List.of("in_app", "push", "email"), List.of("in_app", "push"),
                Map.of("requestId", "r1", "source", "friends"), true, true, NOW, NOW.plusSeconds(5), NOW.plusSeconds(3_600));
        NotificationRecord sparse = notification(id("notification"), "user_a", Map.of(), NOW);

        repository.saveNotification(full);
        repository.saveNotification(sparse);

        assertEquals(full, repository.findNotificationById(full.id()));
        assertEquals(sparse, repository.findNotificationById(sparse.id()));
        assertNull(repository.findNotificationById("notification_missing"));
    }

    @Test
    void markingReadUpdatesTheSameRow() {
        NotificationRecord original = notification(id("notification"), "user_read", Map.of(), NOW);
        repository.saveNotification(original);
        NotificationRecord read = original.markRead(NOW.plusSeconds(30));
        repository.saveNotification(read);

        assertEquals(read, repository.findNotificationById(original.id()));
        assertEquals(1, repository.findNotificationsByUserId("user_read").size());
    }

    @Test
    void notificationsAreListedPerUser() {
        String user = id("user_list");
        NotificationRecord older = notification(id("notification"), user, Map.of(), NOW.minusSeconds(10));
        NotificationRecord newer = notification(id("notification"), user, Map.of(), NOW);
        NotificationRecord stranger = notification(id("notification"), id("user_other"), Map.of(), NOW);
        repository.saveNotification(newer);
        repository.saveNotification(older);
        repository.saveNotification(stranger);

        assertEquals(List.of(older, newer), repository.findNotificationsByUserId(user));
        assertTrue(repository.findAllNotifications().contains(stranger));
    }

    @Test
    void aMessagingDeliveryIsFoundBySourceAndDeliveryId() {
        String delivery = id("delivery");
        NotificationRecord fanOut = notification(
                id("notification"), "user_fan", Map.of("source", "messaging_fanout", "sourceDeliveryId", delivery), NOW);
        NotificationRecord otherSource = notification(
                id("notification"), "user_fan", Map.of("source", "other", "sourceDeliveryId", delivery + "_x"), NOW);
        repository.saveNotification(fanOut);
        repository.saveNotification(otherSource);

        assertEquals(fanOut, repository.findNotificationBySourceDelivery("messaging_fanout", delivery));
        assertNull(repository.findNotificationBySourceDelivery("other", delivery));
        assertNull(repository.findNotificationBySourceDelivery("messaging_fanout", "delivery_missing"));
    }

    @Test
    void deletingANotificationRemovesItsDeliveryHistory() {
        NotificationRecord record = notification(id("notification"), "user_del", Map.of(), NOW);
        repository.saveNotification(record);
        repository.saveDeliveryEvent(event(record, "in_app"));

        assertTrue(repository.deleteNotificationById(record.id()));
        assertFalse(repository.deleteNotificationById(record.id()));
        assertNull(repository.findNotificationById(record.id()));
        assertTrue(repository.findDeliveryEventsByNotificationId(record.id()).isEmpty());
    }

    @Test
    void deliveryEventsKeepInsertionOrderAndAreStoredOnce() {
        NotificationRecord record = notification(id("notification"), "user_events", Map.of(), NOW);
        repository.saveNotification(record);
        NotificationDeliveryEvent first = event(record, "in_app");
        // The later event carries the earlier timestamp: order must follow insertion, not the clock.
        NotificationDeliveryEvent second = new NotificationDeliveryEvent(
                id("event"), record.id(), record.userId(), "push", "skipped", "no device", NOW.minusSeconds(3_600));
        repository.saveDeliveryEvent(first);
        repository.saveDeliveryEvent(second);
        repository.saveDeliveryEvent(second);

        assertEquals(List.of(first, second), repository.findDeliveryEventsByNotificationId(record.id()));
        assertTrue(repository.findDeliveryEventsByNotificationId("notification_missing").isEmpty());
    }

    @Test
    void deviceRoundTripsUpdatesAndIsListedPerUser() {
        String user = id("user_dev");
        DeviceRecord device = new DeviceRecord(
                id("device"), user, "android", "token-" + UUID.randomUUID(), "Pixel", "id", "1.2.3", true, NOW, NOW);
        repository.saveDevice(device);
        assertEquals(device, repository.findDeviceById(device.id()));

        DeviceRecord disabled = device.withEnabled(false, NOW.plusSeconds(1));
        repository.saveDevice(disabled);

        assertEquals(disabled, repository.findDeviceById(device.id()));
        assertEquals(List.of(disabled), repository.findDevicesByUserId(user));
        assertTrue(repository.findDevicesByUserId(id("user_nobody")).isEmpty());
        assertTrue(repository.findAllDevices().contains(disabled));
    }

    @Test
    void theSameTokenCannotBeRegisteredTwiceForOneUser() {
        String user = id("user_token");
        String token = "token-" + UUID.randomUUID();
        repository.saveDevice(new DeviceRecord(id("device"), user, "ios", token, "A", "en", "1", true, NOW, NOW));

        assertThrows(IllegalStateException.class, () -> repository.saveDevice(
                new DeviceRecord(id("device"), user, "ios", token, "B", "en", "1", true, NOW, NOW)));
        // Another user may hold the same token (a shared handset): that is a different registration.
        repository.saveDevice(new DeviceRecord(id("device"), id("user_token"), "ios", token, "C", "en", "1", true, NOW, NOW));
    }

    @Test
    void preferencesRoundTripAndUpdate() {
        String user = id("user_pref");
        assertNull(repository.findPreferencesByUserId(user));

        NotificationPreferences first = new NotificationPreferences(
                true, false, true, "22:00", "06:30", List.of("nearby_memory", "messaging"));
        repository.savePreferences(user, first);
        assertEquals(first, repository.findPreferencesByUserId(user));

        NotificationPreferences second = new NotificationPreferences(true, true, false, null, null, List.of());
        repository.savePreferences(user, second);
        assertEquals(second, repository.findPreferencesByUserId(user));
    }

    private static NotificationDeliveryEvent event(NotificationRecord record, String channel) {
        return new NotificationDeliveryEvent(
                id("event"), record.id(), record.userId(), channel, "delivered", null, NOW);
    }
}
