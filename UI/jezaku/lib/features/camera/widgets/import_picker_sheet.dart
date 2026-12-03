import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:jejaku/features/camera/models/imported_capture_candidate.dart';

/// Lists photos that can be imported as a capture. Resolves to the chosen
/// photo, or null when the sheet is dismissed.
Future<ImportedCaptureCandidate?> showImportPickerSheet(
  BuildContext context, {
  required List<ImportedCaptureCandidate> candidates,
}) {
  return showModalBottomSheet<ImportedCaptureCandidate>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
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
                'Import Photo',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: JzSpacing.xs),
              Text(
                'Choose a photo with location metadata to stage an AR anchor.',
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: JzSpacing.md),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: candidates.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final candidate = candidates[index];
                    return ImportCandidateTile(
                      candidate: candidate,
                      onTap: () => Navigator.pop(sheetContext, candidate),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class ImportCandidateTile extends StatelessWidget {
  const ImportCandidateTile({
    super.key,
    required this.candidate,
    required this.onTap,
  });

  final ImportedCaptureCandidate candidate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: Icon(
          Icons.photo_library_outlined,
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
      title: Text(candidate.title),
      subtitle: Text(
        '${candidate.description}\n${candidate.metadataSummary}',
      ),
      isThreeLine: true,
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
