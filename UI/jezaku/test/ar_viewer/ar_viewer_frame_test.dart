import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/ar_viewer/presentation/ar_viewer_frame.dart';
import 'package:jejaku/features/virtual_wall/models/ar_wall.dart';

ARWall _wall(String id, String title, List<String> memoryIds) {
  return ARWall(
    id: id,
    title: title,
    description: '',
    distanceLabel: '10 m',
    memberCount: 1,
    itemCount: 0,
    isPublic: false,
    isActive: true,
    items: const [],
    linkedMemoryIds: memoryIds,
  );
}

void main() {
  group('wallTitlesByMemoryId', () {
    test('is empty without walls or links', () {
      expect(wallTitlesByMemoryId(const []), isEmpty);
      expect(wallTitlesByMemoryId([_wall('w1', 'Cafe', const [])]), isEmpty);
    });

    test('maps each linked memory to the wall that holds it', () {
      final titles = wallTitlesByMemoryId([
        _wall('w1', 'Cafe', ['m1', 'm2']),
      ]);

      expect(titles, {
        'm1': ['Cafe'],
        'm2': ['Cafe'],
      });
    });

    test('lists every wall a memory is on, in the order given', () {
      final titles = wallTitlesByMemoryId([
        _wall('w1', 'Cafe', ['m1']),
        _wall('w2', 'Old town', ['m1', 'm3']),
      ]);

      expect(titles['m1'], ['Cafe', 'Old town']);
      expect(titles['m3'], ['Old town']);
    });

    test('does not mutate earlier results when adding walls', () {
      final first = wallTitlesByMemoryId([_wall('w1', 'Cafe', ['m1'])]);
      wallTitlesByMemoryId([
        _wall('w1', 'Cafe', ['m1']),
        _wall('w2', 'Old town', ['m1']),
      ]);

      expect(first['m1'], ['Cafe']);
    });
  });
}
