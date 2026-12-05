import 'package:flutter_test/flutter_test.dart';
import 'package:vision_player/features/library/domain/library_sort.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

void main() {
  final items = [
    const MediaItem(
      id: 'beta',
      title: 'Beta',
      source: 'beta',
      kind: MediaKind.file,
      sizeBytes: 300,
      modifiedAt: 100,
    ),
    const MediaItem(
      id: 'alpha',
      title: 'Alpha',
      source: 'alpha',
      kind: MediaKind.file,
      sizeBytes: 100,
      modifiedAt: 300,
      lastPlayedAt: 500,
    ),
    const MediaItem(
      id: 'gamma',
      title: 'Gamma',
      source: 'gamma',
      kind: MediaKind.file,
      sizeBytes: 200,
      modifiedAt: 200,
      lastPlayedAt: 700,
    ),
  ];

  test('sorts library items in every supported order', () {
    List<String> sortedIds(LibrarySort sort) =>
        sortMediaItems(items, sort).map((item) => item.id).toList();

    expect(sortedIds(LibrarySort.nameAscending), ['alpha', 'beta', 'gamma']);
    expect(sortedIds(LibrarySort.nameDescending), ['gamma', 'beta', 'alpha']);
    expect(sortedIds(LibrarySort.modifiedNewest), ['alpha', 'gamma', 'beta']);
    expect(sortedIds(LibrarySort.modifiedOldest), ['beta', 'gamma', 'alpha']);
    expect(sortedIds(LibrarySort.recentlyPlayed), ['gamma', 'alpha', 'beta']);
    expect(sortedIds(LibrarySort.sizeSmallest), ['alpha', 'gamma', 'beta']);
    expect(sortedIds(LibrarySort.sizeLargest), ['beta', 'gamma', 'alpha']);
  });
}
