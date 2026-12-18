import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/home/services/viewer_location.dart';
import 'package:jejaku/features/home/states/viewer_location_provider.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/services/video_playback_controller.dart';
import 'package:jejaku/features/remote_frames/services/memory_api.dart';
import 'package:jejaku/features/remote_frames/states/memory_api_provider.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.handler);

  final FutureOr<ResponseBody> Function(RequestOptions options) handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object body) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

final _approvedVideo = <String, Object?>{
  'mediaContentType': 'video/mp4',
  'moderationStatus': 'approved',
  'mediaStatus': 'active',
  'mediaUrl': 'https://cdn.test/v.mp4',
};

class _Location extends ViewerLocationController {
  _Location(this.location);

  final ViewerLocation location;

  @override
  ViewerLocation build() => location;
}

ProviderContainer _container(
  _Adapter? adapter, {
  ViewerLocation location = const ViewerLocation(
    latitude: -6.2,
    longitude: 106.8,
    isLive: true,
  ),
}) {
  final container = ProviderContainer(
    overrides: [
      viewerLocationProvider.overrideWith(() => _Location(location)),
      if (adapter != null)
        memoryApiProvider.overrideWithValue(
          MemoryApi(
            dio: Dio(BaseOptions(baseUrl: 'http://memory.test'))
              ..httpClientAdapter = adapter,
          ),
        ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<PlaybackFailure?> _failureOf(Future<String> call) async {
  try {
    await call;
  } on RemoteVideoUnavailable catch (unavailable) {
    return unavailable.failure;
  }
  return null;
}

void main() {
  group('remoteVideoSourceProvider', () {
    test('gives the address of an approved video and reports where the '
        'viewer is', () async {
      final adapter = _Adapter((_) => _json(200, _approvedVideo));
      final container = _container(adapter);

      final url = await container.read(remoteVideoSourceProvider)('f-1');

      expect(url, 'https://cdn.test/v.mp4');
      expect(adapter.requests.single.path, '/memories/f-1');
      expect(adapter.requests.single.queryParameters, {
        'lat': -6.2,
        'lng': 106.8,
      });
    });

    test('never sends the fallback origin as the viewer position', () async {
      final adapter = _Adapter((_) => _json(200, _approvedVideo));
      final container = _container(
        adapter,
        location: ViewerLocation.fallback,
      );

      await container.read(remoteVideoSourceProvider)('f-1');

      expect(adapter.requests.single.queryParameters, isEmpty);
    });

    test('a video that is not approved is not available', () async {
      final container = _container(
        _Adapter(
          (_) => _json(200, {..._approvedVideo, 'moderationStatus': 'flagged'}),
        ),
      );

      expect(
        await _failureOf(container.read(remoteVideoSourceProvider)('f-1')),
        PlaybackFailure.notApproved,
      );
    });

    test('the service refusing the viewer is not available', () async {
      for (final status in <int>[401, 403, 404]) {
        final container = _container(_Adapter((_) => _json(status, {})));

        expect(
          await _failureOf(container.read(remoteVideoSourceProvider)('f-1')),
          PlaybackFailure.notApproved,
          reason: '$status',
        );
      }
    });

    test('a server error or no connection is worth retrying', () async {
      for (final status in <int>[500, 503, 408, 429]) {
        final container = _container(_Adapter((_) => _json(status, {})));

        expect(
          await _failureOf(container.read(remoteVideoSourceProvider)('f-1')),
          PlaybackFailure.networkFailed,
          reason: '$status',
        );
      }
      final offline = _container(
        _Adapter(
          (options) => throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          ),
        ),
      );
      expect(
        await _failureOf(offline.read(remoteVideoSourceProvider)('f-1')),
        PlaybackFailure.networkFailed,
      );
    });

    test('a build with no memory service cannot stream', () async {
      final container = _container(null);

      expect(
        await _failureOf(container.read(remoteVideoSourceProvider)('f-1')),
        PlaybackFailure.networkFailed,
      );
    });
  });
}
