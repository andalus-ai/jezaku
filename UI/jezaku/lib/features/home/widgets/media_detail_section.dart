import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart'
    show JzRadius, JzSpacing, JzTypography;
import 'package:jejaku/features/home/presentation/anchor_media_detail_presentation.dart';

/// A titled card of [rows] in the media detail sheet. [trailing] widgets (a
/// copy button, a raw payload preview) follow the rows inside the same card.
class MediaDetailSection extends StatelessWidget {
  const MediaDetailSection({
    super.key,
    required this.title,
    required this.rows,
    this.trailing = const <Widget>[],
  });

  final String title;
  final List<MediaDetailRowData> rows;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(JzRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(JzSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: JzSpacing.sm),
            for (final row in rows) MediaDetailRow(data: row),
            ...trailing,
          ],
        ),
      ),
    );
  }
}

/// An icon, a small label and the value of one [MediaDetailRowData].
class MediaDetailRow extends StatelessWidget {
  const MediaDetailRow({super.key, required this.data});

  final MediaDetailRowData data;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(data.icon, size: 18, color: colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.label,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: JzTypography.label,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: JzSpacing.xxs),
                Text(data.value),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
