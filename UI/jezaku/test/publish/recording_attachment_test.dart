import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/publish/services/capture_publisher.dart';

void main() {
  CaptureSessionState stage({Uint8List? poster}) {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(captureSessionProvider.notifier).stageARRecording(
          capturedAt: DateTime(2026, 12, 17, 9),
          filePath: '/rec/clip.mp4',
          duration: const Duration(seconds: 12),
          frameCount: 360,
          outputFormat: 'mp4',
          posterBytes: poster,
        );
    return container.read(captureSessionProvider);
  }

  test('the cover still travels with the recording attachment', () {
    final cover = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1, 2]);

    final attachment = mediaAttachmentForCapture(stage(poster: cover));

    expect(attachment.type, AnchorMediaType.arRecording);
    expect(attachment.filePath, '/rec/clip.mp4');
    expect(attachment.bytes?.toList(), cover.toList());
  });

  test('without a cover the attachment has no bytes', () {
    final attachment = mediaAttachmentForCapture(stage());

    expect(attachment.type, AnchorMediaType.arRecording);
    expect(attachment.bytes, isNull);
  });
}
