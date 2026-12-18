/// Where a published video can be streamed from, as the memory service
/// answers for one frame.
///
/// Parsing fails closed: anything short of an approved, active video with an
/// http(s) address gives no source, so an unreviewed or removed video is
/// never fetched.
class RemoteVideoSource {
  const RemoteVideoSource({required this.url});

  final String url;

  /// Reads one full memory (`GET /memories/{id}`). Returns null when it is
  /// not an approved video the viewer may stream.
  static RemoteVideoSource? tryParse(Object? json) {
    if (json is! Map) {
      return null;
    }
    final contentType = _text(json['mediaContentType'])?.toLowerCase();
    if (contentType == null || !contentType.startsWith('video/')) {
      return null;
    }
    if (_text(json['moderationStatus'])?.toLowerCase() != 'approved') {
      return null;
    }
    // An absent status is not "active": only an explicit one plays.
    if (_text(json['mediaStatus'])?.toLowerCase() != 'active') {
      return null;
    }
    final url = _text(json['mediaUrl']);
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }
    return RemoteVideoSource(url: url!);
  }

  static String? _text(Object? value) {
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }
}
