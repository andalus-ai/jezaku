import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

/// Where the AR viewer's HUD panels sit, in one place.
///
/// The camera feed fills the screen, so every HUD element is positioned
/// against these insets; keeping them named stops the top banners, the radar
/// and the bottom dock from drifting apart.
abstract final class ARHudLayout {
  /// Gap between a HUD panel and the left/right screen edge.
  static const double edgeInset = JzSpacing.lg;

  /// Top offset of the banners (session interruption, tracking recovery) and
  /// the radar: clears the top control bar.
  static const double bannerTop = 112;

  /// Gap between the bottom dock and the bottom safe-area edge.
  static const double dockBottomInset = 20;

  /// The bottom panel may use at most this share of the screen height, so the
  /// camera view stays visible above it.
  static const double dockMaxHeightFraction = 0.46;
}

/// Pins the bottom panel to the bottom of the HUD `Stack`.
///
/// The panel keeps its natural height up to
/// [ARHudLayout.dockMaxHeightFraction] of the screen; taller content scrolls,
/// starting from the bottom so the primary controls stay in view. Must be a
/// descendant of a `Stack`.
class ARBottomPanelDock extends StatelessWidget {
  const ARBottomPanelDock({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: ARHudLayout.edgeInset,
      right: ARHudLayout.edgeInset,
      bottom: ARHudLayout.dockBottomInset,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height *
              ARHudLayout.dockMaxHeightFraction,
        ),
        child: SingleChildScrollView(
          reverse: true,
          physics: const ClampingScrollPhysics(),
          child: child,
        ),
      ),
    );
  }
}
