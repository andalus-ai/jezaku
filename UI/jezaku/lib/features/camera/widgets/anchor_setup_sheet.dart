import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/features/camera/presentation/camera_presentation.dart';
import 'package:jejaku/features/camera/states/capture_session_provider.dart';

/// Lets the user pick the anchor radius before capturing. Resolves to the
/// chosen preset when "Use Anchor" is pressed, or null when the sheet is
/// dismissed.
Future<CaptureAnchorPreset?> showAnchorSetupSheet(
  BuildContext context, {
  required CaptureAnchorPreset initial,
}) {
  return showModalBottomSheet<CaptureAnchorPreset>(
    context: context,
    showDragHandle: true,
    builder: (_) => AnchorSetupSheet(initial: initial),
  );
}

class AnchorSetupSheet extends StatefulWidget {
  const AnchorSetupSheet({super.key, required this.initial});

  final CaptureAnchorPreset initial;

  @override
  State<AnchorSetupSheet> createState() => _AnchorSetupSheetState();
}

class _AnchorSetupSheetState extends State<AnchorSetupSheet> {
  late CaptureAnchorPreset _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          JzSpacing.lg,
          JzSpacing.xs,
          JzSpacing.lg,
          JzSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Anchor Setup',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: JzSpacing.xs),
            Text(
              'Choose the radius before capturing this AR memory.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: JzSpacing.md),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final preset in CaptureAnchorPreset.values)
                    ListTile(
                      key: ValueKey('anchor_preset_${preset.name}'),
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(iconForAnchorPreset(preset)),
                      title: Text(preset.planLabel),
                      subtitle: Text(preset.description),
                      selected: _selected == preset,
                      trailing: _selected == preset
                          ? const Icon(Icons.check_circle)
                          : const Icon(Icons.circle_outlined),
                      onTap: () => setState(() => _selected = preset),
                    ),
                ],
              ),
            ),
            const SizedBox(height: JzSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('use_anchor_preset_button'),
                onPressed: () => Navigator.pop(context, _selected),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Use Anchor'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
