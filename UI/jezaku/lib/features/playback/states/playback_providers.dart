import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/playback/services/playback_budget.dart';
import 'package:jejaku/features/playback/services/plugin_video_player_port.dart';
import 'package:jejaku/features/playback/services/video_file_check.dart';
import 'package:jejaku/features/playback/services/video_player_port.dart';

/// Opens a decoder for a local file. Tests override it with a fake port.
final videoPlayerPortFactoryProvider = Provider<VideoPlayerPortFactory>(
  (ref) => PluginVideoPlayerPort.new,
);

/// Reads video files for the pre-playback check. Tests override it.
final videoFileProbeProvider = Provider<VideoFileProbe>(
  (ref) => const IoVideoFileProbe(),
);

/// The app-wide limit on videos decoding at the same time.
final playbackBudgetProvider = Provider<PlaybackBudget>(
  (ref) => PlaybackBudget(),
);
