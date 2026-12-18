import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/api/api_failure.dart';
import 'package:jejaku/features/api/authenticated_dio.dart';
import 'package:jejaku/features/home/states/viewer_location_provider.dart';
import 'package:jejaku/features/playback/models/playback_state.dart';
import 'package:jejaku/features/playback/services/video_playback_controller.dart';
import 'package:jejaku/features/remote_frames/services/memory_api.dart';
import 'package:jejaku/features/remote_frames/services/remote_media_loader.dart';
import 'package:jejaku/features/remote_frames/states/remote_frames_controller.dart';

/// The memory service client, or null when this build has no memory service
/// (demo builds, or no `JEZAKU_MEMORY_URL`). Callers treat null as "stay
/// offline".
final memoryApiProvider = Provider<MemoryApi?>((ref) => null);

/// Loads remote pictures over plain HTTP(S), with no sign-in token: picture
/// URLs come from the service and may point at another host.
httpRemoteMediaLoaderOverride() {
  return remoteMediaLoaderProvider.overrideWith((ref) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
      ),
    );
    ref.onDispose(() => dio.close());
    return HttpRemoteMediaLoader(dio: dio);
  });
}

/// Wires the app to a real memory service.
memoryApiOverride({required String baseUrl}) {
  return memoryApiProvider.overrideWith(
    (ref) => MemoryApi(dio: authenticatedDio(ref, baseUrl: baseUrl)),
  );
}

/// Looks up the address of a published video when someone plays it.
///
/// Fails with [RemoteVideoUnavailable]: `notApproved` when the service says
/// the caller may not play it (not approved, removed, out of range, signed
/// out), `networkFailed` when it could not be asked. The viewer's position is
/// sent only from a live fix, never the fallback origin.
final remoteVideoSourceProvider =
    Provider<Future<String> Function(String frameId)>((ref) {
  return (frameId) async {
    final api = ref.read(memoryApiProvider);
    if (api == null) {
      throw const RemoteVideoUnavailable(PlaybackFailure.networkFailed);
    }
    final location = ref.read(viewerLocationProvider);
    try {
      final source = await api.videoSource(
        frameId,
        latitude: location.isLive ? location.latitude : null,
        longitude: location.isLive ? location.longitude : null,
      );
      if (source == null) {
        throw const RemoteVideoUnavailable(PlaybackFailure.notApproved);
      }
      return source.url;
    } on ApiFailure catch (failure) {
      final refused = failure.reason == ApiFailureReason.notAllowed ||
          (failure.statusCode != null &&
              failure.statusCode! >= 400 &&
              failure.statusCode! < 500 &&
              failure.statusCode != 408 &&
              failure.statusCode != 429);
      throw RemoteVideoUnavailable(
        refused ? PlaybackFailure.notApproved : PlaybackFailure.networkFailed,
      );
    }
  };
});
