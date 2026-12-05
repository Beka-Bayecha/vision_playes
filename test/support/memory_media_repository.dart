import 'package:vision_player/data/media_repository.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

class MemoryMediaRepository implements MediaRepository {
  final Map<String, MediaItem> media = {};
  final Map<int, Playlist> playlists = {};
  final Map<int, List<String>> playlistItems = {};
  int _nextPlaylistId = 1;

  @override
  Future<List<MediaItem>> getLibrary({
    String query = '',
    bool favoritesOnly = false,
  }) async {
    return media.values
        .where(
          (item) =>
              item.kind != MediaKind.stream &&
              (!favoritesOnly || item.isFavorite) &&
              item.title.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
  }

  @override
  Future<List<MediaItem>> getImportedFiles() async =>
      media.values.where((item) => item.kind == MediaKind.file).toList();

  @override
  Future<List<MediaItem>> getStreams() async =>
      media.values.where((item) => item.kind == MediaKind.stream).toList();

  @override
  Future<List<MediaItem>> getRecent({int limit = 12}) async {
    final items =
        media.values.where((item) => item.lastPlayedAt != null).toList()
          ..sort((a, b) => b.lastPlayedAt!.compareTo(a.lastPlayedAt!));
    return items.take(limit).toList();
  }

  @override
  Future<List<MediaItem>> getFavorites() async =>
      media.values.where((item) => item.isFavorite).toList();

  @override
  Future<List<Playlist>> getPlaylists() async => playlists.values.toList();

  @override
  Future<List<MediaItem>> getPlaylistItems(int playlistId) async =>
      (playlistItems[playlistId] ?? [])
          .map((id) => media[id])
          .whereType<MediaItem>()
          .toList();

  @override
  Future<void> clearHistory() async {
    for (final entry in media.entries.toList()) {
      final item = entry.value;
      media[entry.key] = MediaItem(
        id: item.id,
        title: item.title,
        source: item.source,
        kind: item.kind,
        durationMs: item.durationMs,
        width: item.width,
        height: item.height,
        sizeBytes: item.sizeBytes,
        folder: item.folder,
        addedAt: item.addedAt,
        modifiedAt: item.modifiedAt,
        isFavorite: item.isFavorite,
      );
    }
  }

  @override
  Future<MediaItem?> getMedia(String id) async => media[id];

  @override
  Future<void> deleteMedia(String id) async {
    media.remove(id);
    for (final entries in playlistItems.values) {
      entries.remove(id);
    }
  }

  @override
  Future<void> renameMedia(String id, String title) async {
    final item = media[id];
    if (item == null) {
      throw StateError('The video is no longer available to rename.');
    }
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'A video name is required');
    }
    media[id] = item.copyWith(title: title.trim());
  }

  @override
  Future<void> upsertMedia(MediaItem item) async {
    final existing = media[item.id];
    media[item.id] = item.copyWith(
      positionMs: existing?.positionMs,
      lastPlayedAt: existing?.lastPlayedAt,
      isFavorite: existing?.isFavorite,
    );
  }

  @override
  Future<void> upsertMediaBatch(List<MediaItem> items) async {
    for (final item in items) {
      await upsertMedia(item);
    }
  }

  @override
  Future<void> savePlayback(String id, int positionMs, int durationMs) async {
    final item = media[id];
    if (item != null) {
      media[id] = item.copyWith(
        positionMs: positionMs,
        durationMs: durationMs,
        lastPlayedAt: DateTime.now().millisecondsSinceEpoch,
      );
    }
  }

  @override
  Future<void> setFavorite(String id, bool favorite) async {
    final item = media[id];
    if (item != null) media[id] = item.copyWith(isFavorite: favorite);
  }

  @override
  Future<int> createPlaylist(String name) async {
    final id = _nextPlaylistId++;
    playlists[id] = Playlist(
      id: id,
      name: name,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    playlistItems[id] = [];
    return id;
  }

  @override
  Future<void> renamePlaylist(int id, String name) async {
    final playlist = playlists[id];
    if (playlist != null) {
      playlists[id] = Playlist(
        id: playlist.id,
        name: name,
        createdAt: playlist.createdAt,
      );
    }
  }

  @override
  Future<void> deletePlaylist(int id) async {
    playlists.remove(id);
    playlistItems.remove(id);
  }

  @override
  Future<void> addToPlaylist(int playlistId, String mediaId) async {
    final items = playlistItems.putIfAbsent(playlistId, () => []);
    if (!items.contains(mediaId)) items.add(mediaId);
  }

  @override
  Future<void> removeFromPlaylist(int playlistId, String mediaId) async {
    playlistItems[playlistId]?.remove(mediaId);
  }

  @override
  Future<void> close() async {}
}
