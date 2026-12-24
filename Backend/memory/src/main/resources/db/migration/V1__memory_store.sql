-- Memory service storage: published frames, their anchor history and the media-event cursor.
-- Owned by the memory service only; other services reach this data through its API.

CREATE TABLE memory (
    id VARCHAR(160) PRIMARY KEY,
    owner_id VARCHAR(160) NOT NULL,
    media_id VARCHAR(160),
    media_status VARCHAR(40),
    moderation_status VARCHAR(40),
    media_url TEXT,
    thumbnail_url TEXT,
    caption TEXT,
    latitude DOUBLE PRECISION NOT NULL CHECK (latitude BETWEEN -90 AND 90),
    longitude DOUBLE PRECISION NOT NULL CHECK (longitude BETWEEN -180 AND 180),
    altitude_meters DOUBLE PRECISION,
    heading_degrees DOUBLE PRECISION,
    compass_degrees DOUBLE PRECISION,
    pitch_degrees DOUBLE PRECISION,
    roll_degrees DOUBLE PRECISION,
    gps_accuracy_meters DOUBLE PRECISION,
    anchor_type VARCHAR(40),
    visibility VARCHAR(40) NOT NULL,
    tags TEXT[] NOT NULL DEFAULT '{}',
    place_id VARCHAR(160),
    captured_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL,
    frame_style VARCHAR(80),
    media_content_type VARCHAR(160),
    media_duration_millis BIGINT,
    altitude_accuracy_meters DOUBLE PRECISION,
    heading_spread_degrees DOUBLE PRECISION
);

CREATE INDEX memory_owner_created_idx ON memory (owner_id, created_at DESC);
CREATE INDEX memory_media_idx ON memory (media_id) WHERE media_id IS NOT NULL;
CREATE INDEX memory_position_idx ON memory (latitude, longitude);

CREATE TABLE memory_anchor_history (
    event_id VARCHAR(160) PRIMARY KEY,
    memory_id VARCHAR(160) NOT NULL REFERENCES memory(id) ON DELETE CASCADE,
    revision INTEGER NOT NULL CHECK (revision > 0),
    actor_user_id VARCHAR(160),
    source VARCHAR(80),
    anchor JSONB NOT NULL,
    recorded_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX memory_anchor_history_memory_idx ON memory_anchor_history (memory_id, revision);

-- Last accepted media-event sequence per media id, so duplicate or stale events stay harmless.
CREATE TABLE memory_media_snapshot_progress (
    media_id VARCHAR(160) PRIMARY KEY,
    last_sequence BIGINT NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL
);
