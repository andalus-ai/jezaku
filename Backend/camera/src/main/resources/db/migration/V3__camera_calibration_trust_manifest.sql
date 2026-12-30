-- S26d: immutable history of offline-root-signed calibration trust manifests.
CREATE TABLE camera_calibration_trust_manifest (
    generation BIGINT PRIMARY KEY CHECK (generation > 0),
    issued_at TIMESTAMPTZ NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    root_key_id VARCHAR(128) NOT NULL,
    signature TEXT NOT NULL,
    canonical_payload TEXT NOT NULL,
    published_at TIMESTAMPTZ NOT NULL,
    published_by VARCHAR(128) NOT NULL,
    CHECK (expires_at > issued_at)
);

CREATE INDEX idx_camera_calibration_trust_manifest_latest
    ON camera_calibration_trust_manifest(generation DESC);

CREATE FUNCTION camera_calibration_trust_manifest_immutable()
RETURNS trigger AS $$
BEGIN
    RAISE EXCEPTION 'camera calibration trust manifests are append-only';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_camera_calibration_trust_manifest_immutable
BEFORE UPDATE OR DELETE ON camera_calibration_trust_manifest
FOR EACH ROW EXECUTE FUNCTION camera_calibration_trust_manifest_immutable();
