import 'package:jejaku/features/sync/services/local_first_sync_runtime.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing;
import 'package:material_ui/material_ui.dart';

class LocalFirstSyncBanner extends StatelessWidget {
  const LocalFirstSyncBanner({
    super.key,
    required this.runtime,
    required this.pendingCount,
  });

  final LocalFirstSyncRuntime runtime;
  final int pendingCount;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final backgroundColor = runtime.canFlushToServer
        ? colorScheme.primaryContainer
        : colorScheme.tertiaryContainer;
    final foregroundColor = runtime.canFlushToServer
        ? colorScheme.onPrimaryContainer
        : colorScheme.onTertiaryContainer;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(JzRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Row(
          children: [
            Icon(
              runtime.canFlushToServer
                  ? Icons.cloud_sync_outlined
                  : Icons.phone_android,
              color: foregroundColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    runtime.modeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foregroundColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: JzSpacing.xxs),
                  Text(
                    runtime.queueMessage(pendingCount),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: foregroundColor),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
