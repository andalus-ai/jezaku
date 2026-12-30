-- Engagement service storage: reactions, comments and bookmarks on spatial content.
-- Owned by the engagement service only. Targets (memories, events, ...) belong to other services, so rows refer to
-- them by type and id without a foreign key. Comments are user-written text: treat this database as user data.

CREATE TABLE engagement_reaction (
    user_id VARCHAR(160) NOT NULL,
    target_type VARCHAR(40) NOT NULL,
    target_id VARCHAR(200) NOT NULL,
    reaction VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    -- One reaction per user and target; reacting again replaces it.
    PRIMARY KEY (user_id, target_type, target_id)
);

CREATE INDEX engagement_reaction_target_idx ON engagement_reaction (target_type, target_id);

CREATE TABLE engagement_comment (
    comment_id VARCHAR(200) PRIMARY KEY,
    user_id VARCHAR(160) NOT NULL,
    target_type VARCHAR(40) NOT NULL,
    target_id VARCHAR(200) NOT NULL,
    body TEXT NOT NULL,
    status VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL
);

-- Listings and counts only ever read active comments of one target.
CREATE INDEX engagement_comment_target_idx ON engagement_comment (target_type, target_id, created_at)
    WHERE status = 'active';

CREATE TABLE engagement_bookmark (
    user_id VARCHAR(160) NOT NULL,
    target_type VARCHAR(40) NOT NULL,
    target_id VARCHAR(200) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (user_id, target_type, target_id)
);

CREATE INDEX engagement_bookmark_target_idx ON engagement_bookmark (target_type, target_id);
CREATE INDEX engagement_bookmark_user_idx ON engagement_bookmark (user_id, created_at DESC);
