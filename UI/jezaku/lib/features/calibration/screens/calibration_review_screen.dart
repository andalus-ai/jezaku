import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/calibration/presentation/calibration_review_presentation.dart';
import 'package:jejaku/features/calibration/services/calibration_corrections.dart';
import 'package:jejaku/features/calibration/widgets/calibration_empty_states.dart';
import 'package:jejaku/features/calibration/widgets/calibration_filter_bar.dart';
import 'package:jejaku/features/calibration/widgets/calibration_queue_summary.dart';
import 'package:jejaku/features/calibration/widgets/calibration_review_card.dart';
import 'package:jejaku/features/calibration/widgets/calibration_snackbars.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/states/anchor_providers.dart';

/// The queue of anchors whose placement needs calibration: a priority summary,
/// a filter by issue and one card per anchor with a suggested correction.
///
/// The screen owns the selected filter and the "apply all" action; the cards
/// live in `widgets/`, the labels and filter rules in
/// `presentation/calibration_review_presentation.dart` and the apply / undo
/// logic in `services/calibration_corrections.dart`.
class CalibrationReviewScreen extends ConsumerStatefulWidget {
  const CalibrationReviewScreen({super.key});

  @override
  ConsumerState<CalibrationReviewScreen> createState() =>
      _CalibrationReviewScreenState();
}

class _CalibrationReviewScreenState
    extends ConsumerState<CalibrationReviewScreen> {
  CalibrationReviewFilter _filter = CalibrationReviewFilter.all;

  @override
  Widget build(BuildContext context) {
    final memories = ref.watch(calibrationReviewMemoriesProvider);
    final filteredMemories =
        memories.where((memory) => _filter.matches(memory)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Calibration Review')),
      body: memories.isEmpty
          ? const EmptyCalibrationState()
          : ListView(
              padding: const EdgeInsets.all(JzSpacing.lg),
              children: [
                CalibrationQueueSummary(
                  memories: memories,
                  actionMemories: filteredMemories,
                  selectedFilter: _filter,
                  onApplyAllSuggestions: () => _applyAllSuggestions(
                    context,
                    filteredMemories,
                  ),
                ),
                const SizedBox(height: JzSpacing.md),
                CalibrationFilterBar(
                  memories: memories,
                  selectedFilter: _filter,
                  onSelected: (filter) => setState(() => _filter = filter),
                ),
                const SizedBox(height: JzSpacing.md),
                if (filteredMemories.isEmpty)
                  FilteredCalibrationEmptyState(filter: _filter)
                else
                  for (final memory in filteredMemories) ...[
                    CalibrationReviewCard(memory: memory),
                    if (memory != filteredMemories.last)
                      const SizedBox(height: JzSpacing.md),
                  ],
              ],
            ),
    );
  }

  void _applyAllSuggestions(
    BuildContext context,
    List<AnchorMemory> memories,
  ) {
    if (memories.isEmpty) {
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final undo = applySuggestedCorrections(
      ref.read(nearbyAnchorsProvider.notifier),
      memories,
    );

    showCalibrationUndoSnackBar(
      messenger: messenger,
      message: suggestionsAppliedMessage(memories.length),
      restoredMessage: calibrationsRestoredMessage(memories.length),
      onUndo: undo,
    );
  }
}
