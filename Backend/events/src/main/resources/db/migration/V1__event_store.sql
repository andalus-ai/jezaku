-- Events service storage: events, RSVPs, check-ins, invitations and the organizer activity log.
-- Owned by the events service only. Invitation and activity rows name users: treat them as user data.

CREATE TABLE event (
    id VARCHAR(160) PRIMARY KEY,
    organizer_id VARCHAR(160) NOT NULL,
    title VARCHAR(300) NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    category VARCHAR(40) NOT NULL,
    visibility VARCHAR(20) NOT NULL,
    place_id VARCHAR(160),
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    altitude_meters DOUBLE PRECISION,
    check_in_radius_meters DOUBLE PRECISION NOT NULL,
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ NOT NULL,
    capacity INTEGER NOT NULL,
    tags TEXT[] NOT NULL DEFAULT '{}',
    anchor_ids TEXT[] NOT NULL DEFAULT '{}',
    status VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX event_organizer_idx ON event (organizer_id);
-- The nearby search only ever reads public events that are still scheduled.
CREATE INDEX event_open_public_idx ON event (ends_at) WHERE status = 'scheduled' AND visibility = 'public';

CREATE TABLE event_rsvp (
    event_id VARCHAR(160) NOT NULL REFERENCES event (id) ON DELETE CASCADE,
    user_id VARCHAR(160) NOT NULL,
    status VARCHAR(20) NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (event_id, user_id)
);

CREATE INDEX event_rsvp_user_idx ON event_rsvp (user_id);

CREATE TABLE event_check_in (
    event_id VARCHAR(160) NOT NULL REFERENCES event (id) ON DELETE CASCADE,
    user_id VARCHAR(160) NOT NULL,
    distance_meters DOUBLE PRECISION NOT NULL,
    checked_in_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (event_id, user_id)
);

CREATE TABLE event_invite (
    id VARCHAR(160) PRIMARY KEY,
    event_id VARCHAR(160) NOT NULL REFERENCES event (id) ON DELETE CASCADE,
    inviter_id VARCHAR(160) NOT NULL,
    invitee_user_id VARCHAR(160) NOT NULL,
    message TEXT NOT NULL DEFAULT '',
    status VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    -- One invitation per invitee and event; inviting again refreshes it.
    UNIQUE (event_id, invitee_user_id)
);

CREATE INDEX event_invite_invitee_idx ON event_invite (invitee_user_id);

-- Append-only; seq keeps the order in which activity was recorded.
CREATE TABLE event_activity (
    seq BIGSERIAL PRIMARY KEY,
    activity_id VARCHAR(160) NOT NULL UNIQUE,
    event_id VARCHAR(160) NOT NULL REFERENCES event (id) ON DELETE CASCADE,
    actor_user_id VARCHAR(160) NOT NULL,
    activity_type VARCHAR(40) NOT NULL,
    target_user_id VARCHAR(160) NOT NULL DEFAULT '',
    detail TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX event_activity_event_idx ON event_activity (event_id, seq);
