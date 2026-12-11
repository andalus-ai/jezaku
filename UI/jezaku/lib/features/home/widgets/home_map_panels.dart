import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class HomeMapContextPanel extends StatelessWidget {
  const HomeMapContextPanel({
    super.key,
    required this.anchorCount,
    required this.radiusMeters,
    required this.nearestPoint,
    required this.wallLinkedCount,
    required this.trailStopCount,
    required this.trailSummaryLabel,
  });

  final int anchorCount;
  final double radiusMeters;
  final AnchorMapPoint? nearestPoint;
  final int wallLinkedCount;
  final int trailStopCount;
  final String? trailSummaryLabel;

  @override
  Widget build(BuildContext context) {
    final nearest = nearestPoint;
    final anchorLabel = anchorCount == 1 ? 'anchor' : 'anchors';

    return DecoratedBox(
      key: const ValueKey('home_map_context_panel'),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(JzRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: JzSpacing.md, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${radiusMeters.round()} m perimeter',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: JzTypography.label,
              ),
            ),
            const SizedBox(height: JzSpacing.xxs),
            Text(
              '$anchorCount $anchorLabel mapped',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.84),
                fontSize: JzTypography.caption,
              ),
            ),
            if (wallLinkedCount > 0) ...[
              const SizedBox(height: JzSpacing.xxs),
              Text(
                '$wallLinkedCount with walls',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.84),
                  fontSize: JzTypography.caption,
                ),
              ),
            ],
            if (nearest != null) ...[
              const SizedBox(height: JzSpacing.xxs),
              Text(
                'Nearest ${nearest.distanceLabel} ${nearest.directionLabel}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.84),
                  fontSize: JzTypography.caption,
                ),
              ),
            ],
            if (trailStopCount > 1) ...[
              const SizedBox(height: JzSpacing.xxs),
              Text(
                'Trail $trailStopCount stops',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.84),
                  fontSize: JzTypography.caption,
                ),
              ),
              if (trailSummaryLabel != null)
                Text(
                  trailSummaryLabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.84),
                    fontSize: JzTypography.caption,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class HomeMapActionBar extends StatelessWidget {
  const HomeMapActionBar({
    super.key,
    required this.canStartTrail,
    required this.canStartArTrail,
    required this.onStartTrail,
    required this.onStartArTrail,
    required this.onOpenArView,
  });

  final bool canStartTrail;
  final bool canStartArTrail;
  final VoidCallback? onStartTrail;
  final VoidCallback? onStartArTrail;
  final VoidCallback onOpenArView;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      key: const ValueKey('home_map_action_bar'),
      alignment: WrapAlignment.spaceBetween,
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton.icon(
          key: const ValueKey('home_start_trail_button'),
          onPressed: canStartTrail ? onStartTrail : null,
          icon: const Icon(Icons.route_outlined),
          label: const Text('Start trail'),
        ),
        FilledButton.tonalIcon(
          key: const ValueKey('home_start_ar_trail_button'),
          onPressed: canStartArTrail ? onStartArTrail : null,
          icon: const Icon(Icons.explore_outlined),
          label: const Text('AR trail'),
        ),
        FilledButton.icon(
          onPressed: onOpenArView,
          icon: const Icon(Icons.view_in_ar),
          label: const Text('AR View'),
        ),
      ],
    );
  }
}

class HomeViewerPositionDot extends StatelessWidget {
  const HomeViewerPositionDot({
    super.key,
    required this.size});

  final Size size;

  @override
  Widget build(BuildContext context) {
    const dotSize = 20.0;
    final center = Offset(size.width / 2, size.height / 2);

    return Positioned(
      left: center.dx - dotSize / 2,
      top: center.dy - dotSize / 2,
      child: Tooltip(
        message: 'Your position',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                blurRadius: 10,
                color: Colors.black.withValues(alpha: 0.24),
              ),
            ],
          ),
          child: const Padding(
            padding: EdgeInsets.all(JzSpacing.xs),
            child: Icon(Icons.my_location, color: Colors.blue, size: 12),
          ),
        ),
      ),
    );
  }
}

class HomeMapPin extends StatelessWidget {
  const HomeMapPin({
    super.key,
    required this.point,
    required this.onTap,
  });

  final AnchorMapPoint point;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final anchor = point.memory;

    return Tooltip(
      message: anchor.title,
      child: Semantics(
        button: true,
        label:
            'Open ${anchor.title}, ${point.distanceLabel} ${point.directionLabel}',
        child: GestureDetector(
          key: ValueKey('home_map_pin_${anchor.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 84,
            height: 64,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: anchor.needsCalibrationReview
                        ? colorScheme.error
                        : anchor.isPrivate
                            ? colorScheme.tertiary
                            : colorScheme.primary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        blurRadius: 12,
                        color: Colors.black.withValues(alpha: 0.24),
                      ),
                    ],
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child:
                        Icon(Icons.photo_camera, color: Colors.white, size: 18),
                  ),
                ),
                const SizedBox(height: 3),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(JzRadius.sm),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: JzSpacing.xxs,
                    ),
                    child: Text(
                      '${point.distanceLabel} ${point.directionLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
