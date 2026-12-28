-- Notification service storage: inbox notifications, registered push devices, per-user preferences and the
-- delivery history of each notification. Owned by the notification service only.

CREATE TABLE notification (
    id VARCHAR(160) PRIMARY KEY,
    user_id VARCHAR(160) NOT NULL,
    type VARCHAR(80) NOT NULL,
    title TEXT,
    body TEXT,
    action_url TEXT,
    severity VARCHAR(40),
    requested_channels TEXT[] NOT NULL DEFAULT '{}',
    delivery_channels TEXT[] NOT NULL DEFAULT '{}',
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    muted BOOLEAN NOT NULL,
    read BOOLEAN NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    read_at TIMESTAMPTZ,
    expires_at TIMESTAMPTZ
);

CREATE INDEX notification_user_idx ON notification (user_id, created_at DESC);
-- A messaging fan-out delivery creates at most one notification; this finds it when a delivery is replayed.
CREATE INDEX notification_source_delivery_idx ON notification ((metadata ->> 'sourceDeliveryId'))
    WHERE metadata ->> 'sourceDeliveryId' IS NOT NULL;

CREATE TABLE notification_device (
    id VARCHAR(160) PRIMARY KEY,
    user_id VARCHAR(160) NOT NULL,
    platform VARCHAR(40) NOT NULL,
    push_token TEXT NOT NULL,
    device_name VARCHAR(200),
    locale VARCHAR(40),
    app_version VARCHAR(80),
    enabled BOOLEAN NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL
);

-- Registering the same token twice for one user updates the same device.
CREATE UNIQUE INDEX notification_device_user_token_uq ON notification_device (user_id, push_token);

CREATE TABLE notification_preferences (
    user_id VARCHAR(160) PRIMARY KEY,
    in_app_enabled BOOLEAN NOT NULL,
    push_enabled BOOLEAN NOT NULL,
    email_enabled BOOLEAN NOT NULL,
    quiet_hours_start VARCHAR(20),
    quiet_hours_end VARCHAR(20),
    muted_types TEXT[] NOT NULL DEFAULT '{}'
);

-- Append-only; ordered by insertion (seq), as the in-memory store returned them.
CREATE TABLE notification_delivery_event (
    seq BIGSERIAL PRIMARY KEY,
    event_id VARCHAR(160) NOT NULL UNIQUE,
    notification_id VARCHAR(160) NOT NULL REFERENCES notification (id) ON DELETE CASCADE,
    user_id VARCHAR(160) NOT NULL,
    channel VARCHAR(40) NOT NULL,
    status VARCHAR(40) NOT NULL,
    reason TEXT,
    created_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX notification_delivery_event_notification_idx ON notification_delivery_event (notification_id, seq);
