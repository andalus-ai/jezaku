-- Profile service storage: one row per user with the public profile, privacy settings and parental controls.
-- Owned by the profile service only. The row holds an age band and guardian settings: treat it as sensitive.

CREATE TABLE profile (
    user_id VARCHAR(160) PRIMARY KEY,
    display_name VARCHAR(200) NOT NULL,
    handle VARCHAR(80) NOT NULL,
    bio TEXT NOT NULL DEFAULT '',
    avatar_url TEXT NOT NULL DEFAULT '',
    age_band VARCHAR(20) NOT NULL,
    interests TEXT[] NOT NULL DEFAULT '{}',
    -- privacy settings
    location_sharing VARCHAR(20) NOT NULL,
    show_on_minimap BOOLEAN NOT NULL,
    public_location_precision_meters DOUBLE PRECISION NOT NULL,
    allow_nearby_discovery BOOLEAN NOT NULL,
    allow_friend_requests BOOLEAN NOT NULL,
    -- parental controls
    parental_enabled BOOLEAN NOT NULL,
    guardian_user_id VARCHAR(160),
    daily_minutes_limit INTEGER NOT NULL,
    restrict_public_posting BOOLEAN NOT NULL,
    require_guardian_for_friend_requests BOOLEAN NOT NULL,
    blocked_categories TEXT[] NOT NULL DEFAULT '{}',
    quiet_hours_start VARCHAR(10),
    quiet_hours_end VARCHAR(10),
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL
);

-- Search only ever looks at profiles that allow nearby discovery.
CREATE INDEX profile_discoverable_idx ON profile (display_name COLLATE "C", user_id) WHERE allow_nearby_discovery;
CREATE INDEX profile_guardian_idx ON profile (guardian_user_id) WHERE guardian_user_id IS NOT NULL;
