-- Journeys service storage: what users do with journeys (sessions, completed checkpoints, badges).
-- The journey catalog (routes, checkpoints, reward badges) is defined in code and is not stored here, so rows
-- refer to journey and checkpoint ids without a foreign key.
-- Owned by the journeys service only.

CREATE TABLE journey_session (
    session_id VARCHAR(200) PRIMARY KEY,
    journey_id VARCHAR(160) NOT NULL,
    user_id VARCHAR(160) NOT NULL,
    status VARCHAR(20) NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    completed_at TIMESTAMPTZ
);

CREATE INDEX journey_session_user_idx ON journey_session (user_id, started_at DESC);

-- One row per completed checkpoint, so two requests completing different checkpoints cannot overwrite each other.
CREATE TABLE journey_session_checkpoint (
    session_id VARCHAR(200) NOT NULL REFERENCES journey_session (session_id) ON DELETE CASCADE,
    checkpoint_id VARCHAR(160) NOT NULL,
    completed_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (session_id, checkpoint_id)
);

CREATE TABLE journey_badge (
    user_id VARCHAR(160) NOT NULL,
    badge_id VARCHAR(160) NOT NULL,
    title VARCHAR(200) NOT NULL,
    journey_id VARCHAR(160) NOT NULL,
    awarded_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (user_id, badge_id)
);
