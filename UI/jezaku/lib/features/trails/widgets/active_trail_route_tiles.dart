import 'package:jejaku/features/trails/models/ar_trail_route.dart';
import 'package:jejaku/features/trails/presentation/active_trail_route_presentation.dart';
import 'package:jejaku/features/trails/presentation/trail_sheet_text.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:material_ui/material_ui.dart';

class ActiveTrailRouteStopTile extends StatelessWidget {
  const ActiveTrailRouteStopTile({
    required this.point,
    required this.stopNumber,
    required this.status,
    required this.onTap,
    required this.onOpenDetails,
  });

  final ARTrailRoutePoint point;
  final int stopNumber;
  final ActiveTrailStopStatus status;
  final VoidCallback onTap;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stopTitle = l10n.trailStopTitle(stopNumber, point.title);
    final statusLabel = '$stopTitle - ${status.actionText(l10n)}';

    return Tooltip(
      message: statusLabel,
      child: Semantics(
        label: statusLabel,
        child: ListTile(
          key: ValueKey('active_trail_route_stop_${point.memoryId}'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: CircleAvatar(
            child: Text('$stopNumber'),
          ),
          title: Text(stopTitle),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(status.actionText(l10n)),
              Text(
                stopContextText(l10n, point),
                key: ValueKey(
                    'active_trail_route_stop_context_${point.memoryId}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: JzTypography.label,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (status == ActiveTrailStopStatus.missing &&
                  status.icon != null)
                Icon(status.icon, size: 18)
              else if (point.isPrivate)
                const Icon(Icons.lock_outline, size: 18)
              else if (status.icon != null)
                Icon(status.icon, size: 18),
              IconButton(
                key: ValueKey(
                    'active_trail_route_stop_details_${point.memoryId}'),
                tooltip: l10n.trailOpenStopDetails,
                icon: const Icon(Icons.info_outline, size: 18),
                onPressed: onOpenDetails,
              ),
            ],
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}

class ActiveTrailRouteLegTile extends StatelessWidget {
  const ActiveTrailRouteLegTile({
    required this.leg,
    required this.status,
  });

  final ARTrailRouteLeg leg;
  final ActiveTrailLegStatus status;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final foregroundColor = switch (status) {
      ActiveTrailLegStatus.current => colorScheme.primary,
      ActiveTrailLegStatus.gap => colorScheme.tertiary,
      _ => colorScheme.onSurfaceVariant,
    };
    final l10n = context.l10n;
    final statusLabel = l10n.trailLegSemantics(
      leg.from.title,
      leg.to.title,
      status.labelText(l10n),
    );

    return Tooltip(
      message: statusLabel,
      child: Semantics(
        label: statusLabel,
        child: Padding(
          key: ValueKey(
            'active_trail_route_leg_${leg.from.memoryId}_${leg.to.memoryId}',
          ),
          padding: const EdgeInsets.only(left: 40, right: JzSpacing.sm, bottom: 6),
          child: Row(
            children: [
              Icon(
                Icons.turn_slight_right,
                color: foregroundColor,
                size: 16,
              ),
              const SizedBox(width: JzSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      leg.toStopText(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foregroundColor,
                        fontSize: JzTypography.label,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      status.labelText(l10n),
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: JzTypography.caption,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
