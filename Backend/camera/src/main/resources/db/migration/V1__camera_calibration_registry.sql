CREATE TABLE camera_calibration_profile (
    profile_id VARCHAR(128) NOT NULL,
    profile_version INTEGER NOT NULL CHECK (profile_version > 0),
    platform_id VARCHAR(64) NOT NULL,
    device_model_id VARCHAR(160) NOT NULL,
    camera_id VARCHAR(128) NOT NULL,
    lens_id VARCHAR(128) NOT NULL,
    sensor_frame_id VARCHAR(160) NOT NULL,
    camera_frame_id VARCHAR(160) NOT NULL,
    image_geometry_fingerprint VARCHAR(256) NOT NULL,
    calibrated_at TIMESTAMPTZ NOT NULL,
    valid_until TIMESTAMPTZ NOT NULL,
    evidence_digest CHAR(64) NOT NULL CHECK (evidence_digest ~ '^[a-fA-F0-9]{64}$'),
    validation_session_id VARCHAR(128) NOT NULL,
    reviewer_id VARCHAR(128) NOT NULL,
    reviewed_at TIMESTAMPTZ NOT NULL,
    reviewer_key_id VARCHAR(128) NOT NULL,
    review_signature TEXT NOT NULL,
    publisher_key_id VARCHAR(128) NOT NULL,
    publisher_signature TEXT NOT NULL,
    profile_payload TEXT NOT NULL,
    status VARCHAR(16) NOT NULL CHECK (status IN ('ACTIVE','REVOKED')),
    published_at TIMESTAMPTZ NOT NULL,
    published_by VARCHAR(128) NOT NULL,
    revoked_at TIMESTAMPTZ,
    revoked_by VARCHAR(128),
    revocation_reason VARCHAR(500),
    PRIMARY KEY (profile_id, profile_version),
    CHECK (valid_until > calibrated_at),
    CHECK (reviewed_at >= calibrated_at),
    CHECK (reviewer_key_id <> publisher_key_id),
    CHECK ((status = 'REVOKED' AND revoked_at IS NOT NULL AND revoked_at >= published_at
            AND revoked_by IS NOT NULL AND revocation_reason IS NOT NULL)
        OR (status = 'ACTIVE' AND revoked_at IS NULL AND revoked_by IS NULL
            AND revocation_reason IS NULL))
);

-- Never allow two simultaneously active versions for the same exact hardware/image identity.
CREATE UNIQUE INDEX uq_camera_calibration_active_identity
ON camera_calibration_profile (
    platform_id, device_model_id, camera_id, lens_id,
    sensor_frame_id, camera_frame_id, image_geometry_fingerprint
) WHERE status = 'ACTIVE';

CREATE INDEX idx_camera_calibration_exact_lookup
ON camera_calibration_profile (
    platform_id, device_model_id, camera_id, lens_id,
    sensor_frame_id, camera_frame_id, image_geometry_fingerprint,
    status, valid_until
);

CREATE TABLE camera_calibration_registry_event (
    event_id UUID PRIMARY KEY,
    profile_id VARCHAR(128) NOT NULL,
    profile_version INTEGER NOT NULL,
    action VARCHAR(16) NOT NULL CHECK (action IN ('PUBLISHED','REVOKED')),
    actor_id VARCHAR(128) NOT NULL,
    occurred_at TIMESTAMPTZ NOT NULL,
    reason VARCHAR(500),
    evidence_digest CHAR(64) NOT NULL,
    signing_key_id VARCHAR(128) NOT NULL,
    signature TEXT NOT NULL,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb
);

CREATE INDEX idx_camera_calibration_registry_history
ON camera_calibration_registry_event(profile_id, profile_version, occurred_at);


-- Registry history is append-only for the application database role.
CREATE FUNCTION camera_calibration_registry_event_immutable()
RETURNS trigger AS $$
BEGIN
    RAISE EXCEPTION 'camera calibration registry events are append-only';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_camera_calibration_registry_event_immutable
BEFORE UPDATE OR DELETE ON camera_calibration_registry_event
FOR EACH ROW EXECUTE FUNCTION camera_calibration_registry_event_immutable();


-- Published calibration content and identity are immutable; only ACTIVE -> REVOKED is allowed.
CREATE FUNCTION camera_calibration_profile_immutable()
RETURNS trigger AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'camera calibration profiles cannot be deleted';
    END IF;
    IF OLD.status <> 'ACTIVE' OR NEW.status <> 'REVOKED'
       OR ROW(
            NEW.profile_id, NEW.profile_version, NEW.platform_id, NEW.device_model_id,
            NEW.camera_id, NEW.lens_id, NEW.sensor_frame_id, NEW.camera_frame_id,
            NEW.image_geometry_fingerprint, NEW.calibrated_at, NEW.valid_until,
            NEW.evidence_digest, NEW.validation_session_id, NEW.reviewer_id, NEW.reviewed_at,
            NEW.reviewer_key_id, NEW.review_signature, NEW.publisher_key_id,
            NEW.publisher_signature, NEW.profile_payload, NEW.published_at, NEW.published_by
       ) IS DISTINCT FROM ROW(
            OLD.profile_id, OLD.profile_version, OLD.platform_id, OLD.device_model_id,
            OLD.camera_id, OLD.lens_id, OLD.sensor_frame_id, OLD.camera_frame_id,
            OLD.image_geometry_fingerprint, OLD.calibrated_at, OLD.valid_until,
            OLD.evidence_digest, OLD.validation_session_id, OLD.reviewer_id, OLD.reviewed_at,
            OLD.reviewer_key_id, OLD.review_signature, OLD.publisher_key_id,
            OLD.publisher_signature, OLD.profile_payload, OLD.published_at, OLD.published_by
       ) THEN
        RAISE EXCEPTION 'published calibration identity and payload are immutable';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_camera_calibration_profile_immutable
BEFORE UPDATE OR DELETE ON camera_calibration_profile
FOR EACH ROW EXECUTE FUNCTION camera_calibration_profile_immutable();
