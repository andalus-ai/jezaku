-- Rewards service storage: the XP ledger and earned badges.
-- Owned by the rewards service only. The badge catalog and XP table are code, not data.

CREATE TABLE reward_event (
    event_id VARCHAR(200) PRIMARY KEY,
    user_id VARCHAR(160) NOT NULL,
    action VARCHAR(60) NOT NULL,
    source_type VARCHAR(60) NOT NULL,
    source_id VARCHAR(200) NOT NULL,
    xp_awarded INTEGER NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    -- A source event earns XP once per user; a repeated report is answered as a duplicate.
    UNIQUE (user_id, action, source_type, source_id)
);

CREATE INDEX reward_event_user_idx ON reward_event (user_id, occurred_at);
-- The weekly leaderboard reads a recent window across all users.
CREATE INDEX reward_event_occurred_idx ON reward_event (occurred_at);

CREATE TABLE reward_badge (
    user_id VARCHAR(160) NOT NULL,
    badge_id VARCHAR(80) NOT NULL,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    category VARCHAR(40) NOT NULL,
    earned_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (user_id, badge_id)
);
