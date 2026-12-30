-- Discovery service storage: the signals users send about discovered items.
-- The discovery catalog is not stored here. Feedback shows what a user saved or hid: treat it as user data.
-- Items belong to other services, so rows refer to them by type and id without a foreign key.
-- Owned by the discovery service only.

CREATE TABLE discovery_feedback (
    user_id VARCHAR(160) NOT NULL,
    target_type VARCHAR(40) NOT NULL,
    target_id VARCHAR(200) NOT NULL,
    action VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    -- One current action per user and item; sending feedback again replaces it.
    PRIMARY KEY (user_id, target_type, target_id)
);
