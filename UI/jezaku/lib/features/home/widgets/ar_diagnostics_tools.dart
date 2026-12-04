import 'dart:convert';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;

String _encodeDiagnostics(Map<String, Object?> diagnostics) {
  return const JsonEncoder.withIndent('  ').convert(diagnostics);
}

/// Copies [diagnostics] as indented JSON to the clipboard and confirms with a
/// snackbar.
class ArDiagnosticsCopyButton extends StatelessWidget {
  const ArDiagnosticsCopyButton({super.key, required this.diagnostics});

  final Map<String, Object?> diagnostics;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        key: const ValueKey('anchor_media_ar_diagnostics_copy_button'),
        onPressed: () => _copy(context),
        icon: const Icon(Icons.copy_all_outlined),
        label: const Text('Copy diagnostics'),
      ),
    );
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(
      ClipboardData(text: _encodeDiagnostics(diagnostics)),
    );
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(content: Text('AR diagnostics copied')),
      );
  }
}

/// The diagnostics map as selectable JSON, folded away until opened.
class ArDiagnosticsPayloadPreview extends StatelessWidget {
  const ArDiagnosticsPayloadPreview({super.key, required this.diagnostics});

  final Map<String, Object?> diagnostics;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Material(
        color: Colors.transparent,
        child: ExpansionTile(
          key: const ValueKey('anchor_media_ar_diagnostics_payload_tile'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
          leading: Icon(
            Icons.data_object_outlined,
            color: colorScheme.primary,
          ),
          title: const Text(
            'Raw payload',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 28, bottom: JzSpacing.sm),
                child: SelectableText(
                  _encodeDiagnostics(diagnostics),
                  key: const ValueKey(
                    'anchor_media_ar_diagnostics_payload_json',
                  ),
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontFamily: 'monospace',
                    fontSize: JzTypography.label,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
