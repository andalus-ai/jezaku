import 'package:jejaku/features/home/models/anchor_map_point.dart';
import 'package:jejaku/features/home/models/anchor_memory.dart';
import 'package:jejaku/features/home/services/anchor_geo_service.dart';
import 'package:jejaku/features/home/services/viewer_location.dart';
import 'package:jejaku/features/trails/models/ar_trail_session.dart';

/// Pure presentation rules of the gallery: which memories a view keeps, how
/// they are ordered and how the result is worded. The screen keeps the chosen
/// view, media filter and sort; these rules are unit tested without a widget.
///
/// These filters only organise what the owner already may see. Who may see a
/// frame at all is decided by the visibility rules, not here.

const _geoService = AnchorGeoService();

/// The gallery's top-level views.
enum GalleryView {
  all('All'),
  ar('AR'),
  media('Media'),
  private('Private'),
  review('Review');

  const GalleryView(this.label);

  final String label;
}

/// The order of the gallery grid.
enum GallerySortOption {
  newest('newest first', 'Newest first'),
  oldest('oldest first', 'Oldest first'),
  nearest('nearest first', 'Nearest first'),
  reactions('most reactions', 'Most reactions');

  const GallerySortOption(this.label, this.menuLabel);

  /// Used in the confirmation sentence, e.g. "Gallery sorted by newest first."
  final String label;

  /// Used in the sort menu.
  final String menuLabel;
}

/// The sub-filter of [GalleryView.media].
enum GalleryMediaFilter {
  all('All media', 'media'),
  photos('Photos', 'photo'),
  arSnapshots('AR snapshots', 'AR snapshot'),
  arRecordings('Recordings', 'AR screen recording'),
  qualityIssues('Quality issues', 'quality issue');

  const GalleryMediaFilter(this.label, this.countLabel);

  final String label;
  final String countLabel;

  /// Whether [attachment] belongs to this media filter.
  bool matches(AnchorMediaAttachment attachment) {
    final type = attachment.type;
    return switch (this) {
      GalleryMediaFilter.all => true,
      GalleryMediaFilter.photos => type == AnchorMediaType.cameraPhoto ||
          type == AnchorMediaType.importedPhoto,
      GalleryMediaFilter.arSnapshots =>
        type == AnchorMediaType.arSnapshot || type == AnchorMediaType.arModel,
      GalleryMediaFilter.arRecordings => type == AnchorMediaType.arRecording,
      GalleryMediaFilter.qualityIssues =>
        attachment.recordingQualityWarningLabel != null,
    };
  }
}

/// The memories [view] keeps (through [mediaFilter] for the media view),
/// ordered by [sort]. [anchors] come newest first and are not modified.
List<AnchorMemory> galleryItemsFor({
  required List<AnchorMemory> anchors,
  required GalleryView view,
  required GalleryMediaFilter mediaFilter,
  required GallerySortOption sort,
  required ViewerLocation origin,
}) {
  final filtered = switch (view) {
    GalleryView.private => anchors.where((a) => a.isPrivate).toList(),
    GalleryView.ar => anchors.where((a) => a.hasArExperience).toList(),
    GalleryView.media => anchors.where((anchor) {
        final attachment = anchor.mediaAttachment;
        return attachment != null && mediaFilter.matches(attachment);
      }).toList(),
    GalleryView.review =>
      anchors.where((a) => a.needsCalibrationReview).toList(),
    GalleryView.all => anchors.toList(),
  };

  return switch (sort) {
    GallerySortOption.newest => filtered,
    GallerySortOption.oldest => filtered.reversed.toList(),
    GallerySortOption.nearest => filtered
      ..sort(
        (a, b) => galleryDistanceMeters(a, origin)
            .compareTo(galleryDistanceMeters(b, origin)),
      ),
    GallerySortOption.reactions => filtered
      ..sort((a, b) => b.reactions.compareTo(a.reactions)),
  };
}

/// How far [anchor] is from [origin]: the real distance while the location is
/// live, otherwise the distance its label claims, or infinity when it has none.
double galleryDistanceMeters(AnchorMemory anchor, ViewerLocation origin) {
  if (origin.isLive) {
    return _geoService.distanceBetweenMeters(
      origin.latitude,
      origin.longitude,
      anchor.latitude,
      anchor.longitude,
    );
  }
  return _geoService.distanceFromLabel(anchor.distanceLabel) ?? double.infinity;
}

/// "3 memories", "1 AR memory", "2 photo memories" ... for the current view.
String galleryCountLabel({
  required int count,
  required GalleryView view,
  required GalleryMediaFilter mediaFilter,
}) {
  final noun = count == 1 ? 'memory' : 'memories';
  if (view == GalleryView.media) {
    return '$count ${mediaFilter.countLabel} $noun';
  }
  final scope = switch (view) {
    GalleryView.ar => 'AR ',
    GalleryView.private => 'private ',
    GalleryView.review => 'review ',
    _ => '',
  };
  return '$count $scope$noun';
}

/// The confirmation shown after the sort changes.
String gallerySortedMessage(GallerySortOption sort) {
  return 'Gallery sorted by ${sort.label}.';
}

/// The AR trail through the gallery's spatial [points], or null when there are
/// none to walk.
ARTrailSession? galleryTrailSessionFor(List<AnchorMapPoint> points) {
  if (points.isEmpty) {
    return null;
  }
  return ARTrailSession.fromMemoryIds(
    title: 'Gallery spatial trail',
    memoryIds: [for (final point in points) point.memory.id],
    source: ARTrailSource.gallery,
  );
}
