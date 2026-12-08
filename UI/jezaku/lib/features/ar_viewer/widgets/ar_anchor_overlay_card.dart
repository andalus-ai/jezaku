import 'package:jejaku/features/ar_viewer/models/ar_memory_projection.dart';
import 'package:jejaku/features/ar_viewer/services/ar_overlay_layout.dart';
import 'package:jejaku/features/ar_viewer/widgets/ar_anchor_bubble.dart';
import 'package:material_ui/material_ui.dart';

/// One floating frame card at the screen position [placement] chose, faded and
/// scaled by how far away it is (the focused card is always prominent).
class ARAnchorOverlayCard extends StatelessWidget {
  const ARAnchorOverlayCard({
    super.key,
    required this.placement,
    required this.stopNumber,
    required this.wallTitles,
    required this.onTap,
  });

  final AROverlayPlacement<ARMemoryProjection> placement;
  final int? stopNumber;
  final List<String> wallTitles;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final anchor = placement.item;
    return Align(
      alignment: placement.alignment,
      child: Opacity(
        opacity: AROverlayLayout.opacity(
          isFocused: placement.isFocused,
          projected: anchor.projection.opacity,
        ),
        child: Transform.scale(
          scale: AROverlayLayout.scale(
            isFocused: placement.isFocused,
            projected: anchor.projection.scale,
          ),
          child: ARAnchorBubble(
            anchor: anchor,
            isFocused: placement.isFocused,
            stopNumber: stopNumber,
            wallTitles: wallTitles,
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}
