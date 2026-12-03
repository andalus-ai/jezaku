import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;

/// What fills the camera area when there is no live preview: while access or
/// the camera is being prepared, when permission is missing or the camera
/// failed (with an action to fix it), and as the success tick after a capture.
class CameraPreviewFallback extends StatelessWidget {
  const CameraPreviewFallback({
    super.key,
    required this.isCaptured,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  /// Shows the success tick instead of the placeholder.
  final bool isCaptured;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    final actionLabel = this.actionLabel;
    final onAction = this.onAction;

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF111827),
            Color(0xFF1F2937),
            Color(0xFF030712),
          ],
        ),
      ),
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: isCaptured
              ? const Icon(
                  Icons.check_circle,
                  key: ValueKey('captured'),
                  color: Colors.white,
                  size: 88,
                )
              : Column(
                  key: const ValueKey('preview'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_camera,
                      color: Colors.white70,
                      size: 72,
                    ),
                    const SizedBox(height: JzSpacing.md),
                    const Text(
                      'AR Camera Preview',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: JzTypography.bodyLarge,
                      ),
                    ),
                    if (message != null) ...[
                      const SizedBox(height: JzSpacing.sm),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Text(
                          message,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: JzTypography.label,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                    if (actionLabel != null && onAction != null) ...[
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: onAction,
                        child: Text(actionLabel),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
