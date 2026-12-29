package tech.kayys.jezaku.events;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.quarkus.test.common.QuarkusTestResource;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.events.EventDtos.GeoPoint;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

/**
 * Exercises the PostgreSQL event store, its Flyway migration and the store selection against a real database.
 * Records written through the repository must read back unchanged.
 */
@QuarkusTest
// Without restrictToAnnotatedClass the container's datasource settings would reach every @QuarkusTest in this
// module and defeat the datasource-free tests.
@QuarkusTestResource(value = PostgresEventTestResource.class, restrictToAnnotatedClass = true)
class JdbcEventRepositoryPostgresTest {
    private static final Instant NOW = Instant.now().truncatedTo(ChronoUnit.MILLIS);

    @Inject
    EventRepository repository;

    @Inject
    JdbcEventRepository jdbcRepository;

    private static String id(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    private static EventRecord event(String id, String organizerId, String visibility, String category,
            String status, Instant endsAt, GeoPoint center) {
        return new EventRecord(id, organizerId, "Title " + id, "About " + id, category, visibility, "place_1", center,
                60.0, endsAt.minusSeconds(3_600), endsAt, 12, List.of("a", "b"), List.of("anchor_1"), status,
                NOW.minusSeconds(120), NOW.minusSeconds(60));
    }

    @Test
    void storeIsTheDatabaseStoreAndDemoEventsAreNotWrittenToIt() {
        // The injected store is a client proxy, so only behaviour tells the stores apart: a row written through
        // it must be visible to the JDBC store, which an in-memory store would not satisfy.
        String eventId = id("event_probe");
        repository.saveEvent(event(eventId, "organizer_probe", "public", "meetup", "scheduled",
                NOW.plusSeconds(7_200), new GeoPoint(-6.89, 107.61, 10.0)));

        assertEquals(eventId, jdbcRepository.findEventById(eventId).id());
        assertNull(jdbcRepository.findEventById("event_seed_campus_walk"));
        assertNull(jdbcRepository.findEventById("event_seed_private_family"));
    }

    @Test
    void eventRoundTripsAndUpdatesInPlace() {
        String eventId = id("event_round");
        EventRecord withAltitude = event(eventId, "organizer_round", "friends", "trail", "scheduled",
                NOW.plusSeconds(7_200), new GeoPoint(-6.890620, 107.610790, 742.5));
        repository.saveEvent(withAltitude);
        assertEquals(withAltitude, repository.findEventById(eventId));

        EventRecord cancelled = withAltitude.withStatus("cancelled", NOW);
        repository.saveEvent(cancelled);
        assertEquals(cancelled, repository.findEventById(eventId));
        assertNull(repository.findEventById(id("event_missing")));
    }

    @Test
    void missingAltitudeAndEmptyListsRoundTrip() {
        String eventId = id("event_flat");
        EventRecord flat = new EventRecord(eventId, "organizer_flat", "Flat", "", "workshop", "public", null,
                new GeoPoint(-6.5, 107.5, null), 50.0, NOW.plusSeconds(60), NOW.plusSeconds(120), 5, List.of(),
                List.of(), "scheduled", NOW, NOW);
        repository.saveEvent(flat);

        EventRecord read = repository.findEventById(eventId);
        assertEquals(flat, read);
        assertNull(read.center().altitudeMeters());
        assertNull(read.placeId());
    }

    @Test
    void openPublicEventsFilterByStatusVisibilityEndAndCategory() {
        String tag = id("cat").replace("_", "");
        String category = "challenge";
        String open = id("event_open");
        repository.saveEvent(event(open, "org_" + tag, "public", category, "scheduled", NOW.plusSeconds(600),
                new GeoPoint(-6.0, 107.0, null)));
        repository.saveEvent(event(id("event_private"), "org_" + tag, "private", category, "scheduled",
                NOW.plusSeconds(600), new GeoPoint(-6.0, 107.0, null)));
        repository.saveEvent(event(id("event_cancelled"), "org_" + tag, "public", category, "cancelled",
                NOW.plusSeconds(600), new GeoPoint(-6.0, 107.0, null)));
        String past = id("event_past");
        repository.saveEvent(event(past, "org_" + tag, "public", category, "scheduled", NOW.minusSeconds(600),
                new GeoPoint(-6.0, 107.0, null)));
        String other = id("event_other");
        repository.saveEvent(event(other, "org_" + tag, "public", "safety", "scheduled", NOW.plusSeconds(600),
                new GeoPoint(-6.0, 107.0, null)));

        List<String> ids = repository.findOpenPublicEvents(NOW, category).stream().map(EventRecord::id).toList();
        assertTrue(ids.contains(open));
        assertTrue(!ids.contains(past) && !ids.contains(other));
        assertEquals(1, repository.findOpenPublicEvents(NOW, category).stream()
                .filter(event -> event.organizerId().equals("org_" + tag)).count());
        assertTrue(repository.findOpenPublicEvents(NOW, null).stream().anyMatch(event -> event.id().equals(other)));
    }

    @Test
    void eventsInvolvingAUserCoverOrganizerRsvpAndInvitation() {
        String user = id("user");
        String organized = id("event_org");
        String rsvped = id("event_rsvp");
        String invited = id("event_inv");
        String unrelated = id("event_none");
        repository.saveEvent(event(organized, user, "public", "meetup", "scheduled", NOW.plusSeconds(900),
                new GeoPoint(-6.0, 107.0, null)));
        repository.saveEvent(event(rsvped, "someone_else", "public", "meetup", "scheduled", NOW.plusSeconds(600),
                new GeoPoint(-6.0, 107.0, null)));
        repository.saveEvent(event(invited, "someone_else", "private", "meetup", "scheduled", NOW.plusSeconds(300),
                new GeoPoint(-6.0, 107.0, null)));
        repository.saveEvent(event(unrelated, "someone_else", "public", "meetup", "scheduled", NOW.plusSeconds(300),
                new GeoPoint(-6.0, 107.0, null)));
        repository.saveRsvp(new RsvpRecord(rsvped, user, "interested", NOW));
        repository.saveInvite(new InviteRecord(id("invite"), invited, "someone_else", user, "Hi", "pending", NOW, NOW));

        List<String> ids = repository.findEventsInvolving(user).stream().map(EventRecord::id).toList();
        assertEquals(3, ids.size());
        assertTrue(ids.containsAll(List.of(organized, rsvped, invited)));
        assertTrue(!ids.contains(unrelated));
    }

    @Test
    void rsvpsAndCheckInsAreOnePerUserAndCountedPerStatus() {
        String eventId = id("event_count");
        repository.saveEvent(event(eventId, "org_count", "public", "meetup", "scheduled", NOW.plusSeconds(600),
                new GeoPoint(-6.0, 107.0, null)));
        assertEquals(EventCounts.NONE, repository.countParticipation(eventId));

        repository.saveRsvp(new RsvpRecord(eventId, "u1", "going", NOW));
        repository.saveRsvp(new RsvpRecord(eventId, "u2", "going", NOW));
        repository.saveRsvp(new RsvpRecord(eventId, "u3", "interested", NOW));
        repository.saveRsvp(new RsvpRecord(eventId, "u4", "declined", NOW));
        // u2 changes their mind: still one row per user.
        repository.saveRsvp(new RsvpRecord(eventId, "u2", "declined", NOW.plusSeconds(5)));
        repository.saveCheckIn(new CheckInRecord(eventId, "u1", 12.5, NOW));
        repository.saveCheckIn(new CheckInRecord(eventId, "u1", 3.25, NOW.plusSeconds(30)));
        repository.saveInvite(new InviteRecord(id("invite"), eventId, "org_count", "u5", "", "pending", NOW, NOW));

        assertEquals(new RsvpRecord(eventId, "u2", "declined", NOW.plusSeconds(5)),
                repository.findRsvp(eventId, "u2"));
        assertNull(repository.findRsvp(eventId, "nobody"));
        assertEquals(new EventCounts(1, 1, 1, 1), repository.countParticipation(eventId));
    }

    @Test
    void invitingAgainRefreshesTheSameInvitationRow() {
        String eventId = id("event_invite");
        repository.saveEvent(event(eventId, "org_invite", "public", "meetup", "scheduled", NOW.plusSeconds(600),
                new GeoPoint(-6.0, 107.0, null)));
        String inviteId = id("invite");
        repository.saveInvite(new InviteRecord(inviteId, eventId, "org_invite", "guest_1", "First", "pending",
                NOW, NOW));
        repository.saveInvite(new InviteRecord(id("invite_again"), eventId, "org_invite", "guest_1", "Second",
                "pending", NOW, NOW.plusSeconds(10)));

        InviteRecord read = repository.findInvite(eventId, "guest_1");
        assertEquals(inviteId, read.id());
        assertEquals("Second", read.message());
        assertEquals(NOW.plusSeconds(10), read.updatedAt());
        assertEquals(1, repository.countParticipation(eventId).invitations());
        assertNull(repository.findInvite(eventId, "guest_2"));
    }

    @Test
    void invitationsOfAUserAreListedNewestFirstAcrossEvents() {
        String user = id("guest");
        String first = id("event_a");
        String second = id("event_b");
        for (String eventId : List.of(first, second)) {
            repository.saveEvent(event(eventId, "org_list", "public", "meetup", "scheduled", NOW.plusSeconds(600),
                    new GeoPoint(-6.0, 107.0, null)));
        }
        repository.saveInvite(new InviteRecord(id("invite"), first, "org_list", user, "", "pending",
                NOW.minusSeconds(100), NOW.minusSeconds(100)));
        repository.saveInvite(new InviteRecord(id("invite"), second, "org_list", user, "", "pending",
                NOW, NOW));

        assertEquals(List.of(second, first),
                repository.findInvitesByInvitee(user).stream().map(InviteRecord::eventId).toList());
        assertEquals(List.of(), repository.findInvitesByInvitee(id("nobody")));
    }

    @Test
    void activityIsReadBackInRecordedOrderEvenWithEqualTimestamps() {
        String eventId = id("event_activity");
        repository.saveEvent(event(eventId, "org_act", "public", "meetup", "scheduled", NOW.plusSeconds(600),
                new GeoPoint(-6.0, 107.0, null)));
        List<EventActivityEvent> recorded = List.of(
                new EventActivityEvent("z_" + id("act"), eventId, "org_act", "invite", "guest", "Join", NOW),
                new EventActivityEvent("a_" + id("act"), eventId, "guest", "rsvp", "guest", "going", NOW),
                new EventActivityEvent("m_" + id("act"), eventId, "guest", "check_in", "guest", "distance=1.0", NOW));
        recorded.forEach(repository::saveActivity);

        assertEquals(recorded, repository.findActivityByEventId(eventId));
        assertEquals(List.of(), repository.findActivityByEventId(id("event_other")));
    }

    @Test
    void checkInOfAnUnknownEventIsRefusedByTheDatabase() {
        // The service validates the event first; the foreign key is the backstop.
        boolean refused = false;
        try {
            repository.saveCheckIn(new CheckInRecord(id("event_ghost"), "u1", 1.0, NOW));
        } catch (IllegalStateException expected) {
            refused = true;
            assertTrue(expected.getMessage().startsWith("The event store could not"));
            assertTrue(!expected.getMessage().contains("INSERT"));
        }
        assertTrue(refused);
    }
}
