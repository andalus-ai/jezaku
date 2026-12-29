package tech.kayys.jezaku.events;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Typed;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@ApplicationScoped
@Typed(InMemoryEventRepository.class)
public class InMemoryEventRepository implements EventRepository {
    private final Map<String, EventRecord> events = new ConcurrentHashMap<>();
    private final Map<String, RsvpRecord> rsvps = new ConcurrentHashMap<>();
    private final Map<String, CheckInRecord> checkIns = new ConcurrentHashMap<>();
    private final Map<String, InviteRecord> invites = new ConcurrentHashMap<>();
    private final Map<String, List<EventActivityEvent>> activity = new ConcurrentHashMap<>();

    @Override
    public void saveEvent(EventRecord event) {
        events.put(event.id(), event);
    }

    @Override
    public EventRecord findEventById(String eventId) {
        return events.get(eventId);
    }

    @Override
    public List<EventRecord> findOpenPublicEvents(Instant endsAfter, String category) {
        return events.values().stream()
                .filter(event -> "scheduled".equals(event.status()))
                .filter(event -> "public".equals(event.visibility()))
                .filter(event -> event.endsAt().isAfter(endsAfter))
                .filter(event -> category == null || event.category().equals(category))
                .toList();
    }

    @Override
    public List<EventRecord> findEventsInvolving(String userId) {
        return events.values().stream()
                .filter(event -> event.organizerId().equals(userId)
                        || rsvps.containsKey(participantKey(event.id(), userId))
                        || invites.containsKey(participantKey(event.id(), userId)))
                .toList();
    }

    @Override
    public void saveRsvp(RsvpRecord rsvp) {
        rsvps.put(participantKey(rsvp.eventId(), rsvp.userId()), rsvp);
    }

    @Override
    public RsvpRecord findRsvp(String eventId, String userId) {
        return rsvps.get(participantKey(eventId, userId));
    }

    @Override
    public void saveCheckIn(CheckInRecord checkIn) {
        checkIns.put(participantKey(checkIn.eventId(), checkIn.userId()), checkIn);
    }

    @Override
    public void saveInvite(InviteRecord invite) {
        invites.put(participantKey(invite.eventId(), invite.inviteeUserId()), invite);
    }

    @Override
    public InviteRecord findInvite(String eventId, String inviteeUserId) {
        return invites.get(participantKey(eventId, inviteeUserId));
    }

    @Override
    public List<InviteRecord> findInvitesByInvitee(String inviteeUserId) {
        return invites.values().stream()
                .filter(invite -> invite.inviteeUserId().equals(inviteeUserId))
                .toList();
    }

    @Override
    public void saveActivity(EventActivityEvent event) {
        activity.compute(event.eventId(), (eventId, events) -> {
            List<EventActivityEvent> updated = new ArrayList<>();
            if (events != null) {
                updated.addAll(events);
            }
            updated.add(event);
            return List.copyOf(updated);
        });
    }

    @Override
    public List<EventActivityEvent> findActivityByEventId(String eventId) {
        return List.copyOf(activity.getOrDefault(eventId, List.of()));
    }

    @Override
    public EventCounts countParticipation(String eventId) {
        int going = 0;
        int interested = 0;
        for (RsvpRecord rsvp : rsvps.values()) {
            if (rsvp.eventId().equals(eventId)) {
                if ("going".equals(rsvp.status())) {
                    going++;
                } else if ("interested".equals(rsvp.status())) {
                    interested++;
                }
            }
        }
        int checkedIn = (int) checkIns.values().stream().filter(c -> c.eventId().equals(eventId)).count();
        int invitations = (int) invites.values().stream().filter(i -> i.eventId().equals(eventId)).count();
        return new EventCounts(going, interested, checkedIn, invitations);
    }

    private String participantKey(String eventId, String userId) {
        return eventId + "->" + userId;
    }
}
