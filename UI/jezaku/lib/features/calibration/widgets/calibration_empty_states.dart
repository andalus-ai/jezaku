import 'package:jejaku/features/calibration/presentation/calibration_review_presentation.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzEmptyState, JzSpacing;
import 'package:material_ui/material_ui.dart';

class EmptyCalibrationState extends StatelessWidget {
  const EmptyCalibrationState();

  @override
  Widget build(BuildContext context) {
    return const JzEmptyState(
      icon: Icon(Icons.verified_outlined),
      title: 'No anchors need calibration',
      description:
          'GPS, compass, and tilt issues will appear here until a manual correction is saved.',
    );
  }
}

class FilteredCalibrationEmptyState extends StatelessWidget {
  const FilteredCalibrationEmptyState({required this.filter});

  final CalibrationReviewFilter filter;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: JzSpacing.lg),
      child: Column(
        children: [
          Icon(filter.icon, color: colorScheme.primary, size: 44),
          const SizedBox(height: 10),
          Text(
            filter.emptyTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            filter.emptyDescription,
            textAlign: TextAlign.center,
            style: TextStyle(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
