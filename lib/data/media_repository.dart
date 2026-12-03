import 'package:vision_player/features/library/domain/media_item.dart';

abstract interface class MediaRepository {
  Future<List<MediaItem>> getLibrary({
    String query = '',
    bool favoritesOnly = false,
  });
  Future<List<MediaItem>> getImportedFiles();
  Future<List<MediaItem>> getStreams();
  Future<List<MediaItem>> getRecent({int limit = 12});
  Future<List<MediaItem>> getFavorites();
  Future<List<Playlist>> getPlaylists();
  Future<List<MediaItem>> getPlaylistItems(int playlistId);
  Future<void> clearHistory();
  Future<MediaItem?> getMedia(String id);
  Future<void> deleteMedia(String id);
  Future<void> renameMedia(String id, String title);
  Future<void> upsertMedia(MediaItem item);
  Future<void> upsertMediaBatch(List<MediaItem> items);
  Future<void> savePlayback(String id, int positionMs, int durationMs);
  Future<void> setFavorite(String id, bool favorite);
  Future<int> createPlaylist(String name);
  Future<void> renamePlaylist(int id, String name);
  Future<void> deletePlaylist(int id);
  Future<void> addToPlaylist(int playlistId, String mediaId);
  Future<void> removeFromPlaylist(int playlistId, String mediaId);
  Future<void> close();
}
