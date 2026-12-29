package tech.kayys.jezaku.events;

/** Participation totals of one event, as shown in its responses. */
record EventCounts(int going, int interested, int checkedIn, int invitations) {
    static final EventCounts NONE = new EventCounts(0, 0, 0, 0);
}
