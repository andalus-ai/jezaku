import 'package:jejaku/features/ar_viewer/widgets/ar_hud_controls.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:material_ui/material_ui.dart';

/// Back, Hide/Show UI and (while the HUD is visible) HUD settings.
class ARTopLeftControls extends StatelessWidget {
  const ARTopLeftControls({
    super.key,
    required this.isHudVisible,
    required this.onBack,
    required this.onToggleHud,
    required this.onOpenSettings,
  });

  final bool isHudVisible;
  final VoidCallback onBack;
  final VoidCallback onToggleHud;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassIconButton(
          tooltip: 'Back',
          icon: Icons.arrow_back,
          onPressed: onBack,
        ),
        const SizedBox(width: JzSpacing.sm),
        GlassPillButton(
          key: const ValueKey('ar_hud_visibility_button'),
          label: isHudVisible ? 'Hide UI' : 'Show UI',
          icon: isHudVisible ? Icons.fullscreen : Icons.fullscreen_exit,
          onPressed: onToggleHud,
        ),
        if (isHudVisible) ...[
          const SizedBox(width: JzSpacing.sm),
          GlassIconButton(
            key: const ValueKey('ar_hud_settings_button'),
            tooltip: 'HUD settings',
            icon: Icons.tune,
            onPressed: onOpenSettings,
          ),
        ],
      ],
    );
  }
}

/// Recenter and photo-card visibility buttons.
class ARTopRightControls extends StatelessWidget {
  const ARTopRightControls({
    super.key,
    required this.areCardsShown,
    required this.onRecenter,
    required this.onToggleCards,
  });

  final bool areCardsShown;
  final VoidCallback onRecenter;
  final VoidCallback onToggleCards;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlassIconButton(
          tooltip: 'Recenter anchors',
          icon: Icons.my_location,
          onPressed: onRecenter,
        ),
        const SizedBox(width: JzSpacing.sm),
        GlassIconButton(
          tooltip: areCardsShown ? 'Hide photo cards' : 'Show photo cards',
          icon: areCardsShown
              ? Icons.image_outlined
              : Icons.hide_image_outlined,
          onPressed: onToggleCards,
        ),
      ],
    );
  }
}
