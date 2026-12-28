-- Media service storage: upload slots, media records, moderation history, the lifecycle event feed that the
-- memory service syncs from, and the state of that sync. Owned by the media service only; other services reach
-- this data through its API.

CREATE TABLE media_upload (
    upload_id VARCHAR(160) PRIMARY KEY,
    owner_id VARCHAR(160) NOT NULL,
    file_name VARCHAR(400),
    content_type VARCHAR(160),
    byte_size BIGINT,
    checksum_sha256 VARCHAR(200),
    purpose VARCHAR(80),
    tags TEXT[] NOT NULL DEFAULT '{}',
    object_key TEXT,
    upload_url TEXT,
    media_url TEXT,
    status VARCHAR(40) NOT NULL,
    moderation_status VARCHAR(40),
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    duration_millis BIGINT,
    poster_media_id VARCHAR(160)
);

CREATE INDEX media_upload_owner_idx ON media_upload (owner_id, created_at DESC);

CREATE TABLE media (
    media_id VARCHAR(160) PRIMARY KEY,
    owner_id VARCHAR(160) NOT NULL,
    file_name VARCHAR(400),
    content_type VARCHAR(160),
    byte_size BIGINT,
    checksum_sha256 VARCHAR(200),
    purpose VARCHAR(80),
    tags TEXT[] NOT NULL DEFAULT '{}',
    object_key TEXT,
    media_url TEXT,
    status VARCHAR(40) NOT NULL,
    moderation_status VARCHAR(40),
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    duration_millis BIGINT,
    poster_media_id VARCHAR(160)
);

CREATE INDEX media_owner_idx ON media (owner_id, created_at DESC);
CREATE INDEX media_moderation_idx ON media (moderation_status, status);

-- Append-only; ordered by insertion (seq), which is how the in-memory store returned them.
CREATE TABLE media_moderation_event (
    seq BIGSERIAL PRIMARY KEY,
    event_id VARCHAR(160) NOT NULL UNIQUE,
    media_id VARCHAR(160) NOT NULL REFERENCES media (media_id) ON DELETE CASCADE,
    reviewer_id VARCHAR(160),
    moderation_status VARCHAR(40),
    previous_status VARCHAR(40),
    next_status VARCHAR(40),
    reason TEXT,
    created_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX media_moderation_event_media_idx ON media_moderation_event (media_id, seq);

-- The event feed is a log that consumers read by sequence number, so it is kept even when the media is gone.
CREATE SEQUENCE media_lifecycle_sequence;

CREATE TABLE media_lifecycle_event (
    sequence BIGINT PRIMARY KEY,
    event_id VARCHAR(160) NOT NULL UNIQUE,
    action VARCHAR(80) NOT NULL,
    media_id VARCHAR(160) NOT NULL,
    owner_id VARCHAR(160),
    media_status VARCHAR(40),
    moderation_status VARCHAR(40),
    purpose VARCHAR(80),
    media_url TEXT,
    memory_attachable BOOLEAN NOT NULL,
    public_memory_eligible BOOLEAN NOT NULL,
    created_at TIMESTAMPTZ NOT NULL
);

-- Last event sequence each consumer (the memory service) has been given.
CREATE TABLE media_sync_checkpoint (
    consumer_id VARCHAR(160) PRIMARY KEY,
    last_sequence BIGINT NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL
);

CREATE TABLE media_memory_sync_run (
    run_id VARCHAR(160) PRIMARY KEY,
    consumer_id VARCHAR(160) NOT NULL,
    after_sequence BIGINT NOT NULL,
    last_sequence BIGINT NOT NULL,
    has_more BOOLEAN NOT NULL,
    event_count INTEGER NOT NULL,
    snapshot_count INTEGER NOT NULL,
    memory_called BOOLEAN NOT NULL,
    outcome VARCHAR(80),
    error_message TEXT,
    started_at TIMESTAMPTZ NOT NULL,
    completed_at TIMESTAMPTZ
);

CREATE INDEX media_memory_sync_run_consumer_idx ON media_memory_sync_run (consumer_id, started_at DESC);
CREATE INDEX media_memory_sync_run_started_idx ON media_memory_sync_run (started_at DESC);

CREATE TABLE media_memory_sync_dispatch (
    dispatch_id VARCHAR(160) PRIMARY KEY,
    dispatched BOOLEAN NOT NULL,
    skipped_reason VARCHAR(200),
    stopped_reason VARCHAR(200),
    recommended_consumer_id VARCHAR(160),
    recommended_path TEXT,
    recommended_after_sequence BIGINT,
    recommended_limit INTEGER,
    latest_run_id VARCHAR(160),
    latest_consumer_id VARCHAR(160),
    latest_outcome VARCHAR(80),
    latest_error_message TEXT,
    requested_run_count INTEGER NOT NULL,
    run_count INTEGER NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    completed_at TIMESTAMPTZ
);

CREATE INDEX media_memory_sync_dispatch_started_idx ON media_memory_sync_dispatch (started_at DESC);
