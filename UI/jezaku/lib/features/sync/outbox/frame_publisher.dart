import 'dart:typed_data';

/// The photo of a frame, ready to upload.
class FramePhoto {
  const FramePhoto({
    required this.bytes,
    required this.fileName,
    required this.contentType,
  });

  final Uint8List bytes;
  final String fileName;

  /// One of the types the media service accepts, such as `image/jpeg`.
  final String contentType;
}

/// The recording of a frame, ready to upload as a video.
///
/// The bytes are not held here (a minute of video is large); the publisher
/// reads [filePath] when it uploads.
class FrameVideo {
  const FrameVideo({
    required this.filePath,
    required this.fileName,
    required this.durationMillis,
    required this.poster,
  });

  /// Where the recording is on this device.
  final String filePath;

  /// The name sent to the media service, such as `memory-1.mp4`.
  final String fileName;

  /// Length in milliseconds, already checked against the product limits
  /// (1 to 60000).
  final int durationMillis;

  /// The still shown before the video plays. Required: other people see the
  /// frame through it.
  final FramePhoto poster;

  /// The only video type the media service accepts.
  String get contentType => 'video/mp4';
}

/// Why a recording is not sent as a video.
enum VideoPublishRefusal {
  /// Longer than the published limit and the person has not allowed longer.
  tooLong,

  /// Longer than the 60 s ceiling, which nothing lifts.
  overCeiling,

  /// The length is not known, so it cannot be checked against the limits.
  unknownLength,

  /// No local file, or it is not an MP4.
  notAVideoFile,

  /// No still frame is available yet to stand in for the video.
  noPoster,

  /// Sending recordings as video is not switched on in this build.
  notEnabled,
}

/// The recording could not be read from this device when it was time to send
/// it (deleted, moved or empty). Not a network problem: trying again later
/// does not help until the file is back.
class FrameVideoUnreadable implements Exception {
  const FrameVideoUnreadable(this.path);

  final String path;

  @override
  String toString() => 'FrameVideoUnreadable($path)';
}

/// What the media service says about an uploaded photo.
enum MediaReview {
  /// Cleared: a public frame may use it.
  approved,

  /// Not reviewed yet.
  pending,

  /// Refused: the frame cannot be published with this photo.
  rejected,
}

/// Everything the memory service needs to create one frame, taken from the
/// local frame at the moment it is sent.
class FramePublishJob {
  const FramePublishJob({
    required this.memoryId,
    required this.ownerId,
    required this.visibility,
    required this.anchorType,
    required this.latitude,
    required this.longitude,
    required this.frameStyle,
    required this.capturedAt,
    this.photo,
    this.video,
    this.videoRefusal,
    this.caption = '',
    this.altitudeMeters,
    this.headingDegrees,
    this.pitchDegrees,
    this.rollDegrees,
    this.gpsAccuracyMeters,
    this.altitudeAccuracyMeters,
    this.headingSpreadDegrees,
  });

  /// The frame's id on this device.
  final String memoryId;

  /// The signed-in user who publishes it.
  final String ownerId;

  /// `private`, `friends` or `public`.
  final String visibility;

  /// `geo`, `visual` or `hybrid`.
  final String anchorType;

  final double latitude;
  final double longitude;
  final String frameStyle;
  final DateTime capturedAt;

  /// The photo to upload, or null for a frame whose media cannot be uploaded
  /// yet (a recording or a 3D object).
  final FramePhoto? photo;

  /// The recording to upload when the frame has one that may be published.
  /// Never set together with [photo].
  final FrameVideo? video;

  /// Why a recording is held back, when the frame has one that may not be
  /// published (see [VideoPublishRefusal]). Null when [video] is set or the
  /// frame has no recording.
  final VideoPublishRefusal? videoRefusal;

  final String caption;
  final double? altitudeMeters;
  final double? headingDegrees;
  final double? pitchDegrees;
  final double? rollDegrees;
  final double? gpsAccuracyMeters;

  /// How far off [altitudeMeters] may be, when the device said so.
  final double? altitudeAccuracyMeters;

  /// How much the compass swung while [headingDegrees] was sampled.
  final double? headingSpreadDegrees;

  bool get isPublic => visibility == 'public';
}

/// The calls the outbox makes to the server. Implementations throw
/// `ApiFailure`; tests use a fake.
abstract interface class FramePublisher {
  /// Uploads [photo] for [ownerId] and returns its media id.
  Future<String> uploadPhoto(FramePhoto photo, {required String ownerId});

  /// Uploads the poster, then [video] with its length and poster, for
  /// [ownerId] and returns the video's media id. Throws
  /// [FrameVideoUnreadable] when the file is gone.
  Future<String> uploadVideo(FrameVideo video, {required String ownerId});

  Future<MediaReview> reviewOf(String mediaId);

  /// Creates the frame from [job] using the uploaded [mediaId] and returns the
  /// frame's id on the server.
  Future<String> createFrame(FramePublishJob job, {required String mediaId});
}

/// Finds the data to send for a frame that is waiting in the outbox.
abstract interface class FramePublishJobSource {
  /// The job for [memoryId] as [ownerId], or null when the frame no longer
  /// exists on this device (it was deleted while waiting).
  FramePublishJob? jobFor(String memoryId, {required String ownerId});
}
