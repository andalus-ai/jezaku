package tech.kayys.jezaku.media;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Instance;
import jakarta.enterprise.inject.Typed;
import jakarta.inject.Inject;

import javax.sql.DataSource;
import java.sql.Array;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.sql.Types;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

/**
 * PostgreSQL store for uploads, media, moderation history, the lifecycle event feed and the memory sync state.
 * Selected instead of the in-memory store when the datasource is active (see {@link MediaRepositoryProducer}).
 * Every statement is parameterized and runs in its own auto-committed unit: each repository call changes one
 * row. Errors never carry SQL text, file names or URLs.
 *
 * <p>Lifecycle sequence numbers come from a database sequence, so they are unique across instances. As in the
 * in-memory store a number is taken just before its event is saved; a consumer that reads in that instant can
 * pass a number whose event is not visible yet.
 */
@ApplicationScoped
@Typed(JdbcMediaRepository.class)
public class JdbcMediaRepository implements MediaRepository, MediaMemorySnapshotSyncOpsStore {
    private static final String UPLOAD_COLUMNS = """
            upload_id, owner_id, file_name, content_type, byte_size, checksum_sha256, purpose, tags, object_key,
            upload_url, media_url, status, moderation_status, expires_at, created_at, updated_at, duration_millis,
            poster_media_id""";
    private static final String MEDIA_COLUMNS = """
            media_id, owner_id, file_name, content_type, byte_size, checksum_sha256, purpose, tags, object_key,
            media_url, status, moderation_status, created_at, updated_at, duration_millis, poster_media_id""";
    private static final String MODERATION_COLUMNS = """
            event_id, media_id, reviewer_id, moderation_status, previous_status, next_status, reason, created_at""";
    private static final String LIFECYCLE_COLUMNS = """
            sequence, event_id, action, media_id, owner_id, media_status, moderation_status, purpose, media_url,
            memory_attachable, public_memory_eligible, created_at""";
    private static final String RUN_COLUMNS = """
            run_id, consumer_id, after_sequence, last_sequence, has_more, event_count, snapshot_count,
            memory_called, outcome, error_message, started_at, completed_at""";
    private static final String DISPATCH_COLUMNS = """
            dispatch_id, dispatched, skipped_reason, stopped_reason, recommended_consumer_id, recommended_path,
            recommended_after_sequence, recommended_limit, latest_run_id, latest_consumer_id, latest_outcome,
            latest_error_message, requested_run_count, run_count, started_at, completed_at""";

    @Inject
    Instance<DataSource> dataSource;

    // ---- uploads -----------------------------------------------------------------------------------------

    @Override
    public void saveUpload(UploadRecord upload) {
        String sql = "INSERT INTO media_upload (" + UPLOAD_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, "
                + "?, ?, ?, ?, ?) ON CONFLICT (upload_id) DO UPDATE SET "
                + "owner_id = EXCLUDED.owner_id, file_name = EXCLUDED.file_name, "
                + "content_type = EXCLUDED.content_type, byte_size = EXCLUDED.byte_size, "
                + "checksum_sha256 = EXCLUDED.checksum_sha256, purpose = EXCLUDED.purpose, tags = EXCLUDED.tags, "
                + "object_key = EXCLUDED.object_key, upload_url = EXCLUDED.upload_url, "
                + "media_url = EXCLUDED.media_url, status = EXCLUDED.status, "
                + "moderation_status = EXCLUDED.moderation_status, expires_at = EXCLUDED.expires_at, "
                + "created_at = EXCLUDED.created_at, updated_at = EXCLUDED.updated_at, "
                + "duration_millis = EXCLUDED.duration_millis, poster_media_id = EXCLUDED.poster_media_id";
        execute("save an upload", sql, (connection, statement) -> {
            int i = 1;
            statement.setString(i++, upload.uploadId());
            statement.setString(i++, upload.ownerId());
            statement.setString(i++, upload.fileName());
            statement.setString(i++, upload.contentType());
            statement.setLong(i++, upload.byteSize());
            statement.setString(i++, upload.checksumSha256());
            statement.setString(i++, upload.purpose());
            setTags(connection, statement, i++, upload.tags());
            statement.setString(i++, upload.objectKey());
            statement.setString(i++, upload.uploadUrl());
            statement.setString(i++, upload.mediaUrl());
            statement.setString(i++, upload.status());
            statement.setString(i++, upload.moderationStatus());
            statement.setTimestamp(i++, timestamp(upload.expiresAt()));
            statement.setTimestamp(i++, timestamp(upload.createdAt()));
            statement.setTimestamp(i++, timestamp(upload.updatedAt()));
            setNullableLong(statement, i++, upload.durationMillis());
            statement.setString(i, upload.posterMediaId());
        });
    }

    @Override
    public UploadRecord findUploadById(String uploadId) {
        return queryOne("read an upload",
                "SELECT " + UPLOAD_COLUMNS + " FROM media_upload WHERE upload_id = ?",
                statement -> statement.setString(1, uploadId),
                rows -> new UploadRecord(
                        rows.getString("upload_id"),
                        rows.getString("owner_id"),
                        rows.getString("file_name"),
                        rows.getString("content_type"),
                        rows.getLong("byte_size"),
                        rows.getString("checksum_sha256"),
                        rows.getString("purpose"),
                        tags(rows),
                        rows.getString("object_key"),
                        rows.getString("upload_url"),
                        rows.getString("media_url"),
                        rows.getString("status"),
                        rows.getString("moderation_status"),
                        instant(rows, "expires_at"),
                        instant(rows, "created_at"),
                        instant(rows, "updated_at"),
                        nullableLong(rows, "duration_millis"),
                        rows.getString("poster_media_id")));
    }

    // ---- media -------------------------------------------------------------------------------------------

    @Override
    public void saveMedia(MediaRecord media) {
        String sql = "INSERT INTO media (" + MEDIA_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (media_id) DO UPDATE SET "
                + "owner_id = EXCLUDED.owner_id, file_name = EXCLUDED.file_name, "
                + "content_type = EXCLUDED.content_type, byte_size = EXCLUDED.byte_size, "
                + "checksum_sha256 = EXCLUDED.checksum_sha256, purpose = EXCLUDED.purpose, tags = EXCLUDED.tags, "
                + "object_key = EXCLUDED.object_key, media_url = EXCLUDED.media_url, status = EXCLUDED.status, "
                + "moderation_status = EXCLUDED.moderation_status, created_at = EXCLUDED.created_at, "
                + "updated_at = EXCLUDED.updated_at, duration_millis = EXCLUDED.duration_millis, "
                + "poster_media_id = EXCLUDED.poster_media_id";
        execute("save media", sql, (connection, statement) -> {
            int i = 1;
            statement.setString(i++, media.mediaId());
            statement.setString(i++, media.ownerId());
            statement.setString(i++, media.fileName());
            statement.setString(i++, media.contentType());
            statement.setLong(i++, media.byteSize());
            statement.setString(i++, media.checksumSha256());
            statement.setString(i++, media.purpose());
            setTags(connection, statement, i++, media.tags());
            statement.setString(i++, media.objectKey());
            statement.setString(i++, media.mediaUrl());
            statement.setString(i++, media.status());
            statement.setString(i++, media.moderationStatus());
            statement.setTimestamp(i++, timestamp(media.createdAt()));
            statement.setTimestamp(i++, timestamp(media.updatedAt()));
            setNullableLong(statement, i++, media.durationMillis());
            statement.setString(i, media.posterMediaId());
        });
    }

    @Override
    public MediaRecord findMediaById(String mediaId) {
        return queryOne("read media",
                "SELECT " + MEDIA_COLUMNS + " FROM media WHERE media_id = ?",
                statement -> statement.setString(1, mediaId),
                JdbcMediaRepository::mapMedia);
    }

    @Override
    public List<MediaRecord> findAllMedia() {
        return queryList("list media",
                "SELECT " + MEDIA_COLUMNS + " FROM media ORDER BY created_at, media_id",
                statement -> {
                },
                JdbcMediaRepository::mapMedia);
    }

    // ---- moderation history ------------------------------------------------------------------------------

    @Override
    public void saveModerationEvent(MediaModerationEvent event) {
        String sql = "INSERT INTO media_moderation_event (" + MODERATION_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?) "
                + "ON CONFLICT (event_id) DO NOTHING";
        execute("save a moderation event", sql, (connection, statement) -> {
            statement.setString(1, event.eventId());
            statement.setString(2, event.mediaId());
            statement.setString(3, event.reviewerId());
            statement.setString(4, event.moderationStatus());
            statement.setString(5, event.previousStatus());
            statement.setString(6, event.nextStatus());
            statement.setString(7, event.reason());
            statement.setTimestamp(8, timestamp(event.createdAt()));
        });
    }

    @Override
    public List<MediaModerationEvent> findModerationEventsByMediaId(String mediaId) {
        return queryList("read moderation events",
                "SELECT " + MODERATION_COLUMNS + " FROM media_moderation_event WHERE media_id = ? ORDER BY seq",
                statement -> statement.setString(1, mediaId),
                rows -> new MediaModerationEvent(
                        rows.getString("event_id"),
                        rows.getString("media_id"),
                        rows.getString("reviewer_id"),
                        rows.getString("moderation_status"),
                        rows.getString("previous_status"),
                        rows.getString("next_status"),
                        rows.getString("reason"),
                        instant(rows, "created_at")));
    }

    // ---- lifecycle event feed ----------------------------------------------------------------------------

    @Override
    public MediaLifecycleEventRecord saveLifecycleEvent(MediaLifecycleEventRecord event) {
        String sql = "INSERT INTO media_lifecycle_event (" + LIFECYCLE_COLUMNS
                + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING";
        execute("save a lifecycle event", sql, (connection, statement) -> {
            int i = 1;
            statement.setLong(i++, event.sequence());
            statement.setString(i++, event.eventId());
            statement.setString(i++, event.action());
            statement.setString(i++, event.mediaId());
            statement.setString(i++, event.ownerId());
            statement.setString(i++, event.mediaStatus());
            statement.setString(i++, event.moderationStatus());
            statement.setString(i++, event.purpose());
            statement.setString(i++, event.mediaUrl());
            statement.setBoolean(i++, event.memoryAttachable());
            statement.setBoolean(i++, event.publicMemoryEligible());
            statement.setTimestamp(i, timestamp(event.createdAt()));
        });
        return event;
    }

    @Override
    public long nextLifecycleSequence() {
        return queryOne("take a lifecycle sequence number", "SELECT nextval('media_lifecycle_sequence')",
                statement -> {
                },
                rows -> rows.getLong(1));
    }

    @Override
    public long latestLifecycleSequence() {
        // The last number handed out, or 0 when none has been: what the in-memory counter reports.
        return queryOne("read the latest lifecycle sequence",
                "SELECT CASE WHEN is_called THEN last_value ELSE 0 END FROM media_lifecycle_sequence",
                statement -> {
                },
                rows -> rows.getLong(1));
    }

    @Override
    public List<MediaLifecycleEventRecord> findLifecycleEventsAfter(long sequence, int limit) {
        return queryList("read lifecycle events",
                "SELECT " + LIFECYCLE_COLUMNS + " FROM media_lifecycle_event WHERE sequence > ? "
                        + "ORDER BY sequence LIMIT ?",
                statement -> {
                    statement.setLong(1, sequence);
                    statement.setInt(2, limit);
                },
                rows -> new MediaLifecycleEventRecord(
                        rows.getLong("sequence"),
                        rows.getString("event_id"),
                        rows.getString("action"),
                        rows.getString("media_id"),
                        rows.getString("owner_id"),
                        rows.getString("media_status"),
                        rows.getString("moderation_status"),
                        rows.getString("purpose"),
                        rows.getString("media_url"),
                        rows.getBoolean("memory_attachable"),
                        rows.getBoolean("public_memory_eligible"),
                        instant(rows, "created_at")));
    }

    // ---- memory sync state -------------------------------------------------------------------------------

    @Override
    public MediaSyncCheckpointRecord saveSyncCheckpoint(MediaSyncCheckpointRecord checkpoint) {
        execute("save a sync checkpoint",
                "INSERT INTO media_sync_checkpoint (consumer_id, last_sequence, updated_at) VALUES (?, ?, ?) "
                        + "ON CONFLICT (consumer_id) DO UPDATE SET last_sequence = EXCLUDED.last_sequence, "
                        + "updated_at = EXCLUDED.updated_at",
                (connection, statement) -> {
                    statement.setString(1, checkpoint.consumerId());
                    statement.setLong(2, checkpoint.lastSequence());
                    statement.setTimestamp(3, timestamp(checkpoint.updatedAt()));
                });
        return checkpoint;
    }

    @Override
    public MediaSyncCheckpointRecord findSyncCheckpoint(String consumerId) {
        return queryOne("read a sync checkpoint",
                "SELECT consumer_id, last_sequence, updated_at FROM media_sync_checkpoint WHERE consumer_id = ?",
                statement -> statement.setString(1, consumerId),
                rows -> new MediaSyncCheckpointRecord(
                        rows.getString("consumer_id"), rows.getLong("last_sequence"), instant(rows, "updated_at")));
    }

    @Override
    public List<String> findMemorySnapshotSyncConsumerIds() {
        // Bytewise order, like the sorted set the in-memory store builds.
        return queryList("list sync consumers",
                "SELECT consumer_id FROM (SELECT consumer_id FROM media_sync_checkpoint "
                        + "UNION SELECT consumer_id FROM media_memory_sync_run) AS consumers "
                        + "ORDER BY consumer_id COLLATE \"C\"",
                statement -> {
                },
                rows -> rows.getString(1));
    }

    @Override
    public MediaMemorySnapshotSyncRunRecord saveMemorySnapshotSyncRun(MediaMemorySnapshotSyncRunRecord run) {
        execute("save a sync run",
                "INSERT INTO media_memory_sync_run (" + RUN_COLUMNS + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                        + "ON CONFLICT (run_id) DO UPDATE SET consumer_id = EXCLUDED.consumer_id, "
                        + "after_sequence = EXCLUDED.after_sequence, last_sequence = EXCLUDED.last_sequence, "
                        + "has_more = EXCLUDED.has_more, event_count = EXCLUDED.event_count, "
                        + "snapshot_count = EXCLUDED.snapshot_count, memory_called = EXCLUDED.memory_called, "
                        + "outcome = EXCLUDED.outcome, error_message = EXCLUDED.error_message, "
                        + "started_at = EXCLUDED.started_at, completed_at = EXCLUDED.completed_at",
                (connection, statement) -> {
                    int i = 1;
                    statement.setString(i++, run.runId());
                    statement.setString(i++, run.consumerId());
                    statement.setLong(i++, run.afterSequence());
                    statement.setLong(i++, run.lastSequence());
                    statement.setBoolean(i++, run.hasMore());
                    statement.setInt(i++, run.eventCount());
                    statement.setInt(i++, run.snapshotCount());
                    statement.setBoolean(i++, run.memoryCalled());
                    statement.setString(i++, run.outcome());
                    statement.setString(i++, run.errorMessage());
                    statement.setTimestamp(i++, timestamp(run.startedAt()));
                    statement.setTimestamp(i, timestamp(run.completedAt()));
                });
        return run;
    }

    @Override
    public List<MediaMemorySnapshotSyncRunRecord> findMemorySnapshotSyncRuns(String consumerId, int limit) {
        return queryList("read sync runs",
                "SELECT " + RUN_COLUMNS + " FROM media_memory_sync_run WHERE (?::varchar IS NULL OR consumer_id = ?) "
                        + "ORDER BY started_at DESC, run_id DESC LIMIT ?",
                statement -> {
                    statement.setString(1, consumerId);
                    statement.setString(2, consumerId);
                    statement.setInt(3, limit);
                },
                rows -> new MediaMemorySnapshotSyncRunRecord(
                        rows.getString("run_id"),
                        rows.getString("consumer_id"),
                        rows.getLong("after_sequence"),
                        rows.getLong("last_sequence"),
                        rows.getBoolean("has_more"),
                        rows.getInt("event_count"),
                        rows.getInt("snapshot_count"),
                        rows.getBoolean("memory_called"),
                        rows.getString("outcome"),
                        rows.getString("error_message"),
                        instant(rows, "started_at"),
                        instant(rows, "completed_at")));
    }

    @Override
    public MediaMemorySnapshotSyncDispatchRecord saveMemorySnapshotSyncDispatch(
            MediaMemorySnapshotSyncDispatchRecord dispatch) {
        execute("save a sync dispatch",
                "INSERT INTO media_memory_sync_dispatch (" + DISPATCH_COLUMNS
                        + ") VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                        + "ON CONFLICT (dispatch_id) DO UPDATE SET dispatched = EXCLUDED.dispatched, "
                        + "skipped_reason = EXCLUDED.skipped_reason, stopped_reason = EXCLUDED.stopped_reason, "
                        + "recommended_consumer_id = EXCLUDED.recommended_consumer_id, "
                        + "recommended_path = EXCLUDED.recommended_path, "
                        + "recommended_after_sequence = EXCLUDED.recommended_after_sequence, "
                        + "recommended_limit = EXCLUDED.recommended_limit, latest_run_id = EXCLUDED.latest_run_id, "
                        + "latest_consumer_id = EXCLUDED.latest_consumer_id, "
                        + "latest_outcome = EXCLUDED.latest_outcome, "
                        + "latest_error_message = EXCLUDED.latest_error_message, "
                        + "requested_run_count = EXCLUDED.requested_run_count, run_count = EXCLUDED.run_count, "
                        + "started_at = EXCLUDED.started_at, completed_at = EXCLUDED.completed_at",
                (connection, statement) -> {
                    int i = 1;
                    statement.setString(i++, dispatch.dispatchId());
                    statement.setBoolean(i++, dispatch.dispatched());
                    statement.setString(i++, dispatch.skippedReason());
                    statement.setString(i++, dispatch.stoppedReason());
                    statement.setString(i++, dispatch.recommendedConsumerId());
                    statement.setString(i++, dispatch.recommendedPath());
                    setNullableLong(statement, i++, dispatch.recommendedAfterSequence());
                    if (dispatch.recommendedLimit() == null) {
                        statement.setNull(i++, Types.INTEGER);
                    } else {
                        statement.setInt(i++, dispatch.recommendedLimit());
                    }
                    statement.setString(i++, dispatch.latestRunId());
                    statement.setString(i++, dispatch.latestConsumerId());
                    statement.setString(i++, dispatch.latestOutcome());
                    statement.setString(i++, dispatch.latestErrorMessage());
                    statement.setInt(i++, dispatch.requestedRunCount());
                    statement.setInt(i++, dispatch.runCount());
                    statement.setTimestamp(i++, timestamp(dispatch.startedAt()));
                    statement.setTimestamp(i, timestamp(dispatch.completedAt()));
                });
        return dispatch;
    }

    @Override
    public List<MediaMemorySnapshotSyncDispatchRecord> findMemorySnapshotSyncDispatches(int limit) {
        return queryList("read sync dispatches",
                "SELECT " + DISPATCH_COLUMNS + " FROM media_memory_sync_dispatch "
                        + "ORDER BY started_at DESC, dispatch_id DESC LIMIT ?",
                statement -> statement.setInt(1, limit),
                rows -> new MediaMemorySnapshotSyncDispatchRecord(
                        rows.getString("dispatch_id"),
                        rows.getBoolean("dispatched"),
                        rows.getString("skipped_reason"),
                        rows.getString("stopped_reason"),
                        rows.getString("recommended_consumer_id"),
                        rows.getString("recommended_path"),
                        nullableLong(rows, "recommended_after_sequence"),
                        nullableInt(rows, "recommended_limit"),
                        rows.getString("latest_run_id"),
                        rows.getString("latest_consumer_id"),
                        rows.getString("latest_outcome"),
                        rows.getString("latest_error_message"),
                        rows.getInt("requested_run_count"),
                        rows.getInt("run_count"),
                        instant(rows, "started_at"),
                        instant(rows, "completed_at")));
    }

    // ---- plumbing ----------------------------------------------------------------------------------------

    @FunctionalInterface
    private interface Binder {
        void bind(Connection connection, PreparedStatement statement) throws SQLException;
    }

    @FunctionalInterface
    private interface ParameterSetter {
        void set(PreparedStatement statement) throws SQLException;
    }

    @FunctionalInterface
    private interface RowMapper<T> {
        T map(ResultSet rows) throws SQLException;
    }

    private void execute(String operation, String sql, Binder binder) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            binder.bind(connection, statement);
            statement.executeUpdate();
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private <T> T queryOne(String operation, String sql, ParameterSetter parameters, RowMapper<T> mapper) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            parameters.set(statement);
            try (ResultSet rows = statement.executeQuery()) {
                return rows.next() ? mapper.map(rows) : null;
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private <T> List<T> queryList(String operation, String sql, ParameterSetter parameters, RowMapper<T> mapper) {
        try (Connection connection = dataSource.get().getConnection();
                PreparedStatement statement = connection.prepareStatement(sql)) {
            parameters.set(statement);
            try (ResultSet rows = statement.executeQuery()) {
                List<T> result = new ArrayList<>();
                while (rows.next()) {
                    result.add(mapper.map(rows));
                }
                return List.copyOf(result);
            }
        } catch (SQLException exception) {
            throw failure(operation, exception);
        }
    }

    private static MediaRecord mapMedia(ResultSet rows) throws SQLException {
        return new MediaRecord(
                rows.getString("media_id"),
                rows.getString("owner_id"),
                rows.getString("file_name"),
                rows.getString("content_type"),
                rows.getLong("byte_size"),
                rows.getString("checksum_sha256"),
                rows.getString("purpose"),
                tags(rows),
                rows.getString("object_key"),
                rows.getString("media_url"),
                rows.getString("status"),
                rows.getString("moderation_status"),
                instant(rows, "created_at"),
                instant(rows, "updated_at"),
                nullableLong(rows, "duration_millis"),
                rows.getString("poster_media_id"));
    }

    private static void setTags(Connection connection, PreparedStatement statement, int index, List<String> tags)
            throws SQLException {
        List<String> values = tags == null ? List.of() : tags;
        Array array = connection.createArrayOf("text", values.toArray(new String[0]));
        statement.setArray(index, array);
    }

    private static List<String> tags(ResultSet rows) throws SQLException {
        Array array = rows.getArray("tags");
        if (array == null) {
            return List.of();
        }
        List<String> tags = List.copyOf(Arrays.asList((String[]) array.getArray()));
        array.free();
        return tags;
    }

    private static Timestamp timestamp(Instant value) {
        return value == null ? null : Timestamp.from(value);
    }

    private static Instant instant(ResultSet rows, String column) throws SQLException {
        Timestamp value = rows.getTimestamp(column);
        return value == null ? null : value.toInstant();
    }

    private static void setNullableLong(PreparedStatement statement, int index, Long value) throws SQLException {
        if (value == null) {
            statement.setNull(index, Types.BIGINT);
        } else {
            statement.setLong(index, value);
        }
    }

    private static Long nullableLong(ResultSet rows, String column) throws SQLException {
        long value = rows.getLong(column);
        return rows.wasNull() ? null : value;
    }

    private static Integer nullableInt(ResultSet rows, String column) throws SQLException {
        int value = rows.getInt(column);
        return rows.wasNull() ? null : value;
    }

    private static IllegalStateException failure(String operation, SQLException exception) {
        // Deliberately no SQL, parameters or row content: media records carry file names and storage URLs.
        return new IllegalStateException("The media store could not " + operation + ".", exception);
    }
}
