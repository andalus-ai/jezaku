package tech.kayys.jezaku.events;

import org.junit.jupiter.api.Test;
import tech.kayys.jezaku.events.EventDtos.GeoPoint;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;

class InMemoryEventRepositoryTest {
    @Test
    void savesFindsAndListsEventRecords() {
        InMemoryEventRepository repository = new InMemoryEventRepository();
        Instant now = Instant.parse("2026-05-30T00:00:00Z");
        EventRecord event = new EventRecord(
                "event_repo",
                "organizer_repo",
                "Repository Meetup",
                "Repository backed event.",
                "meetup",
                "public",
                "place_repo",
                new GeoPoint(-6.890620, 107.610790, 742.0),
                50.0,
                now.plusSeconds(3_600),
                now.plusSeconds(7_200),
                20,
                List.of("repo"),
                List.of("anchor_repo"),
                "scheduled",
                now,
                now);
        RsvpRecord rsvp = new RsvpRecord("event_repo", "guest_repo", "going", now);
        CheckInRecord checkIn = new CheckInRecord("event_repo", "guest_repo", 1.25, now);
        InviteRecord invite = new InviteRecord(
                "invite_repo",
                "event_repo",
                "organizer_repo",
                "guest_repo",
                "Join us.",
                "pending",
                now,
                now);
        EventActivityEvent activity = new EventActivityEvent(
                "activity_repo",
                "event_repo",
                "organizer_repo",
                "invite",
                "guest_repo",
                "Join us.",
                now);

        repository.saveEvent(event);
        repository.saveRsvp(rsvp);
        repository.saveCheckIn(checkIn);
        repository.saveInvite(invite);
        repository.saveActivity(activity);

        assertEquals(event, repository.findEventById("event_repo"));
        assertEquals(rsvp, repository.findRsvp("event_repo", "guest_repo"));
        assertEquals(invite, repository.findInvite("event_repo", "guest_repo"));
        assertEquals(List.of(invite), repository.findInvitesByInvitee("guest_repo"));
        assertEquals(List.of(), repository.findInvitesByInvitee("someone_else"));
        assertEquals(List.of(activity), repository.findActivityByEventId("event_repo"));
        assertEquals(new EventCounts(1, 0, 1, 1), repository.countParticipation("event_repo"));
        assertEquals(EventCounts.NONE, repository.countParticipation("event_missing"));
    }

    @Test
    void openPublicEventsExcludeCancelledPrivatePastAndOtherCategories() {
        InMemoryEventRepository repository = new InMemoryEventRepository();
        Instant now = Instant.parse("2026-05-30T00:00:00Z");
        EventRecord open = event("open", "public", "meetup", "scheduled", now.plusSeconds(600));
        repository.saveEvent(open);
        repository.saveEvent(event("private", "private", "meetup", "scheduled", now.plusSeconds(600)));
        repository.saveEvent(event("cancelled", "public", "meetup", "cancelled", now.plusSeconds(600)));
        repository.saveEvent(event("past", "public", "meetup", "scheduled", now.minusSeconds(600)));
        repository.saveEvent(event("trail", "public", "trail", "scheduled", now.plusSeconds(600)));

        assertEquals(2, repository.findOpenPublicEvents(now, null).size());
        assertEquals(List.of(open), repository.findOpenPublicEvents(now, "meetup"));
    }

    @Test
    void eventsInvolvingAUserCoverOrganizerRsvpAndInvitation() {
        InMemoryEventRepository repository = new InMemoryEventRepository();
        Instant now = Instant.parse("2026-05-30T00:00:00Z");
        repository.saveEvent(event("organized", "public", "meetup", "scheduled", now.plusSeconds(600)));
        repository.saveEvent(event("rsvped", "public", "meetup", "scheduled", now.plusSeconds(600)));
        repository.saveEvent(event("invited", "private", "meetup", "scheduled", now.plusSeconds(600)));
        repository.saveEvent(event("unrelated", "public", "meetup", "scheduled", now.plusSeconds(600)));
        repository.saveRsvp(new RsvpRecord("event_rsvped", "guest", "interested", now));
        repository.saveInvite(new InviteRecord("invite_1", "event_invited", "organizer_x", "guest", "", "pending",
                now, now));

        assertEquals(List.of("event_invited", "event_rsvped"), ids(repository.findEventsInvolving("guest")));
        assertEquals(4, repository.findEventsInvolving("organizer_x").size());
    }

    private static List<String> ids(List<EventRecord> events) {
        return events.stream().map(EventRecord::id).sorted().toList();
    }

    private static EventRecord event(String name, String visibility, String category, String status, Instant endsAt) {
        return new EventRecord("event_" + name, "organizer_x", "Title " + name, "", category, visibility, null,
                new GeoPoint(-6.89, 107.61, null), 50.0, endsAt.minusSeconds(300), endsAt, 10, List.of(), List.of(),
                status, endsAt.minusSeconds(900), endsAt.minusSeconds(900));
    }
}
