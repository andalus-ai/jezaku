package tech.kayys.jezaku.events;

import java.time.Instant;
import java.util.List;

/**
 * Storage for events, RSVPs, check-ins, invitations and the organizer activity log. Every read is scoped to what the
 * caller needs (one event, one user, the open public events), so a database-backed store never has to hand the
 * whole data set to the service.
 */
interface EventRepository {
    void saveEvent(EventRecord event);

    EventRecord findEventById(String eventId);

    /**
     * Public, still scheduled events that end after {@code endsAfter}, optionally of one category ({@code null} for
     * all). Distance filtering stays in the service.
     */
    List<EventRecord> findOpenPublicEvents(Instant endsAfter, String category);

    /** Events the user organizes, has an RSVP for or has been invited to. */
    List<EventRecord> findEventsInvolving(String userId);

    void saveRsvp(RsvpRecord rsvp);

    RsvpRecord findRsvp(String eventId, String userId);

    void saveCheckIn(CheckInRecord checkIn);

    void saveInvite(InviteRecord invite);

    InviteRecord findInvite(String eventId, String inviteeUserId);

    /** Invitations addressed to the user, in no particular order. */
    List<InviteRecord> findInvitesByInvitee(String inviteeUserId);

    void saveActivity(EventActivityEvent activity);

    /** The event's activity in the order it was recorded. */
    List<EventActivityEvent> findActivityByEventId(String eventId);

    EventCounts countParticipation(String eventId);
}
