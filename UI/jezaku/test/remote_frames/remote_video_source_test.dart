import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/remote_frames/models/remote_video_source.dart';

Map<String, Object?> _video({
  Object? contentType = 'video/mp4',
  Object? moderation = 'approved',
  Object? status = 'active',
  Object? url = 'https://cdn.test/v.mp4',
}) =>
    <String, Object?>{
      'mediaContentType': contentType,
      'moderationStatus': moderation,
      'mediaStatus': status,
      'mediaUrl': url,
    };

void main() {
  group('RemoteVideoSource.tryParse', () {
    test('an approved, active video gives its address', () {
      expect(
        RemoteVideoSource.tryParse(_video())!.url,
        'https://cdn.test/v.mp4',
      );
    });

    test('anything that is not a video gives nothing', () {
      expect(RemoteVideoSource.tryParse(_video(contentType: 'image/jpeg')),
          isNull);
      expect(RemoteVideoSource.tryParse(_video(contentType: null)), isNull);
      expect(RemoteVideoSource.tryParse('nope'), isNull);
      expect(RemoteVideoSource.tryParse(null), isNull);
    });

    test('a video that is not approved is never fetched', () {
      for (final moderation in <Object?>[
        'pending',
        'flagged',
        'rejected',
        'something-new',
        null,
      ]) {
        expect(
          RemoteVideoSource.tryParse(_video(moderation: moderation)),
          isNull,
          reason: '$moderation',
        );
      }
    });

    test('a video that is not active is never fetched', () {
      for (final status in <Object?>['rejected', 'deleted', 'pending', null]) {
        expect(
          RemoteVideoSource.tryParse(_video(status: status)),
          isNull,
          reason: '$status',
        );
      }
    });

    test('only an http(s) address is accepted', () {
      for (final url in <Object?>[
        null,
        '',
        'file:///sdcard/v.mp4',
        'javascript:alert(1)',
        'ftp://cdn.test/v.mp4',
        '/relative/v.mp4',
        'https://',
      ]) {
        expect(
          RemoteVideoSource.tryParse(_video(url: url)),
          isNull,
          reason: '$url',
        );
      }
      expect(
        RemoteVideoSource.tryParse(_video(url: 'http://10.0.2.2/v.mp4')),
        isNotNull,
      );
    });
  });
}
