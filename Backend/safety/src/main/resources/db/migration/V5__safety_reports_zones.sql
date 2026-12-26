-- Safety reports, the review history of each report and guardian safety zones.
-- Owned by the safety service only; other services reach this data through its API.

CREATE TABLE safety_report (
    report_id VARCHAR(160) PRIMARY KEY,
    reporter_id VARCHAR(160) NOT NULL,
    target_type VARCHAR(40) NOT NULL,
    target_id VARCHAR(160) NOT NULL,
    target_user_id VARCHAR(160) NOT NULL DEFAULT '',
    reason VARCHAR(60) NOT NULL,
    details TEXT NOT NULL DEFAULT '',
    evidence_media_ids TEXT[] NOT NULL DEFAULT '{}',
    -- A report may carry no position; when it does, latitude and longitude are both set.
    latitude DOUBLE PRECISION CHECK (latitude BETWEEN -90 AND 90),
    longitude DOUBLE PRECISION CHECK (longitude BETWEEN -180 AND 180),
    altitude_meters DOUBLE PRECISION,
    status VARCHAR(40) NOT NULL,
    action VARCHAR(40) NOT NULL,
    reviewer_id VARCHAR(160) NOT NULL DEFAULT '',
    review_notes TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    CONSTRAINT safety_report_position_complete CHECK ((latitude IS NULL) = (longitude IS NULL))
);

CREATE INDEX safety_report_status_idx ON safety_report (status);
CREATE INDEX safety_report_target_user_idx ON safety_report (target_user_id);

-- Append-only: rows are added when a report is reviewed and removed only together with their report.
CREATE TABLE safety_review_event (
    seq BIGSERIAL PRIMARY KEY,
    event_id VARCHAR(160) NOT NULL UNIQUE,
    report_id VARCHAR(160) NOT NULL REFERENCES safety_report (report_id) ON DELETE CASCADE,
    reviewer_id VARCHAR(160) NOT NULL,
    previous_status VARCHAR(40) NOT NULL,
    next_status VARCHAR(40) NOT NULL,
    previous_action VARCHAR(40) NOT NULL,
    next_action VARCHAR(40) NOT NULL,
    notes TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX safety_review_event_report_idx ON safety_review_event (report_id, seq);

CREATE TABLE safety_zone (
    zone_id VARCHAR(160) PRIMARY KEY,
    guardian_id VARCHAR(160) NOT NULL,
    user_id VARCHAR(160) NOT NULL,
    name VARCHAR(200) NOT NULL,
    latitude DOUBLE PRECISION NOT NULL CHECK (latitude BETWEEN -90 AND 90),
    longitude DOUBLE PRECISION NOT NULL CHECK (longitude BETWEEN -180 AND 180),
    altitude_meters DOUBLE PRECISION,
    radius_meters DOUBLE PRECISION NOT NULL CHECK (radius_meters > 0),
    zone_type VARCHAR(40) NOT NULL,
    active BOOLEAN NOT NULL,
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX safety_zone_user_idx ON safety_zone (user_id);
CREATE INDEX safety_zone_guardian_idx ON safety_zone (guardian_id);
