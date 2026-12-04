import 'package:jejaku/features/ar_viewer/models/ar_memory_scene_diagnostics.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

/// One labelled figure in the scene diagnostics sheet.
class DiagnosticsRow extends StatelessWidget {
  const DiagnosticsRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white54, size: 18),
          const SizedBox(width: 10),
          SizedBox(
            width: 74,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white60,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A frame whose cloud anchor failed, with the reason and what to do about
/// it. Tappable (announced as a button) when [onTap] focuses that frame.
class DiagnosticsIssueTile extends StatelessWidget {
  const DiagnosticsIssueTile({
    super.key,
    required this.issue,
    this.onTap,
  });

  final ARMemoryCloudAnchorIssue issue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final handleTap = onTap;
    Widget tile = Container(
      key: ValueKey('ar_scene_diagnostics_issue_${issue.memoryId}'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: JzSpacing.sm),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(JzRadius.sm),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber,
            color: Colors.redAccent.shade100,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  issue.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  issue.reasonLabel,
                  style: TextStyle(
                    color: Colors.redAccent.shade100,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.tips_and_updates_outlined,
                      color: Colors.cyanAccent.shade100,
                      size: 14,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        issue.actionLabel,
                        style: TextStyle(
                          color: Colors.cyanAccent.shade100,
                          fontWeight: FontWeight.w700,
                          fontSize: JzTypography.label,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  issue.memoryId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: JzTypography.label,
                  ),
                ),
              ],
            ),
          ),
          if (handleTap != null) ...[
            const SizedBox(width: JzSpacing.sm),
            Icon(
              Icons.center_focus_strong,
              color: Colors.cyanAccent.shade100,
              size: 18,
            ),
          ],
        ],
      ),
    );
    if (handleTap == null) {
      return tile;
    }
    tile = Semantics(
      button: true,
      onTap: handleTap,
      hint: 'Double tap to focus this diagnostic anchor',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: handleTap,
          child: tile,
        ),
      ),
    );
    return tile;
  }
}
