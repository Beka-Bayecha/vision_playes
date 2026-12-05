import 'package:material_ui/material_ui.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

enum LibrarySort {
  nameAscending,
  nameDescending,
  modifiedNewest,
  modifiedOldest,
  recentlyPlayed,
  sizeSmallest,
  sizeLargest,
}

extension LibrarySortPresentation on LibrarySort {
  String get label => switch (this) {
    LibrarySort.nameAscending => 'Name: A–Z',
    LibrarySort.nameDescending => 'Name: Z–A',
    LibrarySort.modifiedNewest => 'Date modified: newest',
    LibrarySort.modifiedOldest => 'Date modified: oldest',
    LibrarySort.recentlyPlayed => 'Recently played',
    LibrarySort.sizeSmallest => 'Size: small to big',
    LibrarySort.sizeLargest => 'Size: big to small',
  };

  String get shortLabel => switch (this) {
    LibrarySort.nameAscending => 'A–Z',
    LibrarySort.nameDescending => 'Z–A',
    LibrarySort.modifiedNewest => 'Newest',
    LibrarySort.modifiedOldest => 'Oldest',
    LibrarySort.recentlyPlayed => 'Played',
    LibrarySort.sizeSmallest => 'Small',
    LibrarySort.sizeLargest => 'Big',
  };

  IconData get icon => switch (this) {
    LibrarySort.nameAscending ||
    LibrarySort.nameDescending => Icons.sort_by_alpha_rounded,
    LibrarySort.modifiedNewest ||
    LibrarySort.modifiedOldest => Icons.update_rounded,
    LibrarySort.recentlyPlayed => Icons.history_rounded,
    LibrarySort.sizeSmallest ||
    LibrarySort.sizeLargest => Icons.storage_rounded,
  };
}

List<MediaItem> sortMediaItems(Iterable<MediaItem> items, LibrarySort sort) {
  final sorted = items.toList();
  sorted.sort((a, b) {
    final byName = a.title.toLowerCase().compareTo(b.title.toLowerCase());
    final comparison = switch (sort) {
      LibrarySort.nameAscending => byName,
      LibrarySort.nameDescending => -byName,
      LibrarySort.modifiedNewest => b.modifiedAt.compareTo(a.modifiedAt),
      LibrarySort.modifiedOldest => a.modifiedAt.compareTo(b.modifiedAt),
      LibrarySort.recentlyPlayed => (b.lastPlayedAt ?? 0).compareTo(
        a.lastPlayedAt ?? 0,
      ),
      LibrarySort.sizeSmallest => a.sizeBytes.compareTo(b.sizeBytes),
      LibrarySort.sizeLargest => b.sizeBytes.compareTo(a.sizeBytes),
    };
    if (comparison != 0) return comparison;
    return byName != 0 ? byName : a.id.compareTo(b.id);
  });
  return sorted;
}
