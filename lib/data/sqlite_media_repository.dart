import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:vision_player/data/media_database_migration.dart';
import 'package:vision_player/data/media_repository.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

class SqliteMediaRepository implements MediaRepository {
  Future<Database>? _opening;

  Future<Database> get _db => _opening ??= _open();

  Future<Database> _open() async {
    final directory = await getDatabasesPath();
    await const MediaDatabaseMigration().migrate(directory);
    final path = p.join(directory, MediaDatabaseMigration.databaseName);
    return openDatabase(
      path,
      version: 2,
      onConfigure: (database) => database.execute('PRAGMA foreign_keys = ON'),
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE media (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            source TEXT NOT NULL,
            kind TEXT NOT NULL,
            duration_ms INTEGER NOT NULL DEFAULT 0,
            width INTEGER NOT NULL DEFAULT 0,
            height INTEGER NOT NULL DEFAULT 0,
            size_bytes INTEGER NOT NULL DEFAULT 0,
            folder TEXT NOT NULL DEFAULT '',
            added_at INTEGER NOT NULL DEFAULT 0,
            modified_at INTEGER NOT NULL DEFAULT 0,
            position_ms INTEGER NOT NULL DEFAULT 0,
            last_played_at INTEGER,
            is_favorite INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await database.execute('''
          CREATE TABLE playlists (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE playlist_items (
            playlist_id INTEGER NOT NULL,
            media_id TEXT NOT NULL,
            position INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (playlist_id, media_id),
            FOREIGN KEY (playlist_id) REFERENCES playlists(id) ON DELETE CASCADE,
            FOREIGN KEY (media_id) REFERENCES media(id) ON DELETE CASCADE
          )
        ''');
        await database.execute(
          'CREATE INDEX media_recent_idx ON media(last_played_at DESC)',
        );
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await database.execute(
            'ALTER TABLE media ADD COLUMN modified_at INTEGER NOT NULL DEFAULT 0',
          );
          await database.execute(
            'UPDATE media SET modified_at = added_at WHERE modified_at = 0',
          );
        }
      },
    );
  }

  @override
  Future<List<MediaItem>> getLibrary({
    String query = '',
    bool favoritesOnly = false,
  }) async {
    final database = await _db;
    final where = <String>["kind != 'stream'"];
    final args = <Object?>[];
    if (favoritesOnly) where.add('is_favorite = 1');
    if (query.trim().isNotEmpty) {
      where.add('title LIKE ? COLLATE NOCASE');
      args.add('%${query.trim()}%');
    }
    final rows = await database.query(
      'media',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'added_at DESC, title COLLATE NOCASE ASC',
    );
    return rows.map(MediaItem.fromRow).toList(growable: false);
  }

  @override
  Future<List<MediaItem>> getImportedFiles() async {
    final rows = await (await _db).query(
      'media',
      where: "kind = 'file'",
      orderBy: 'added_at DESC',
    );
    return rows.map(MediaItem.fromRow).toList(growable: false);
  }

  @override
  Future<List<MediaItem>> getStreams() async {
    final rows = await (await _db).query(
      'media',
      where: "kind = 'stream'",
      orderBy: 'added_at DESC',
    );
    return rows.map(MediaItem.fromRow).toList(growable: false);
  }

  @override
  Future<List<MediaItem>> getRecent({int limit = 12}) async {
    final rows = await (await _db).query(
      'media',
      where: 'last_played_at IS NOT NULL',
      orderBy: 'last_played_at DESC',
      limit: limit,
    );
    return rows.map(MediaItem.fromRow).toList(growable: false);
  }

  @override
  Future<List<MediaItem>> getFavorites() async {
    final rows = await (await _db).query(
      'media',
      where: 'is_favorite = 1',
      orderBy: 'last_played_at DESC, added_at DESC',
    );
    return rows.map(MediaItem.fromRow).toList(growable: false);
  }

  @override
  Future<List<Playlist>> getPlaylists() async {
    final rows = await (await _db).rawQuery('''
      SELECT p.id, p.name, p.created_at, COUNT(pi.media_id) AS video_count
      FROM playlists p
      LEFT JOIN playlist_items pi ON pi.playlist_id = p.id
      GROUP BY p.id
      ORDER BY p.created_at DESC
    ''');
    return rows.map(Playlist.fromRow).toList(growable: false);
  }

  @override
  Future<List<MediaItem>> getPlaylistItems(int playlistId) async {
    final rows = await (await _db).rawQuery(
      '''
      SELECT m.* FROM media m
      INNER JOIN playlist_items pi ON pi.media_id = m.id
      WHERE pi.playlist_id = ?
      ORDER BY pi.position ASC, m.title COLLATE NOCASE ASC
      ''',
      [playlistId],
    );
    return rows.map(MediaItem.fromRow).toList(growable: false);
  }

  @override
  Future<void> clearHistory() async {
    await (await _db).update('media', {
      'position_ms': 0,
      'last_played_at': null,
    }, where: 'last_played_at IS NOT NULL');
  }

  @override
  Future<MediaItem?> getMedia(String id) async {
    final rows = await (await _db).query(
      'media',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : MediaItem.fromRow(rows.single);
  }

  @override
  Future<void> deleteMedia(String id) async {
    await (await _db).delete('media', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> renameMedia(String id, String title) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'A video name is required');
    }
    final updated = await (await _db).update(
      'media',
      {'title': normalizedTitle},
      where: 'id = ?',
      whereArgs: [id],
    );
    if (updated == 0) {
      throw StateError('The video is no longer available to rename.');
    }
  }

  @override
  Future<void> upsertMedia(MediaItem item) async {
    final database = await _db;
    await _upsert(database, item);
  }

  @override
  Future<void> upsertMediaBatch(List<MediaItem> items) async {
    final database = await _db;
    await database.transaction((transaction) async {
      for (final item in items) {
        await _upsert(transaction, item);
      }
    });
  }

  Future<void> _upsert(DatabaseExecutor database, MediaItem item) async {
    final row = item.toRow();
    await database.rawInsert(
      '''
      INSERT INTO media (
        id, title, source, kind, duration_ms, width, height, size_bytes,
        folder, added_at, modified_at, position_ms, last_played_at, is_favorite
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
        title = CASE
          WHEN excluded.kind = 'device' THEN media.title
          ELSE excluded.title
        END,
        source = excluded.source,
        kind = excluded.kind,
        duration_ms = excluded.duration_ms,
        width = excluded.width,
        height = excluded.height,
        size_bytes = excluded.size_bytes,
        folder = excluded.folder,
        added_at = excluded.added_at,
        modified_at = excluded.modified_at
      ''',
      [
        row['id'],
        row['title'],
        row['source'],
        row['kind'],
        row['duration_ms'],
        row['width'],
        row['height'],
        row['size_bytes'],
        row['folder'],
        row['added_at'],
        row['modified_at'],
        row['position_ms'],
        row['last_played_at'],
        row['is_favorite'],
      ],
    );
  }

  @override
  Future<void> savePlayback(String id, int positionMs, int durationMs) async {
    await (await _db).update(
      'media',
      {
        'position_ms': positionMs.clamp(0, durationMs),
        'duration_ms': durationMs,
        'last_played_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> setFavorite(String id, bool favorite) async {
    await (await _db).update(
      'media',
      {'is_favorite': favorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<int> createPlaylist(String name) async {
    return (await _db).insert('playlists', {
      'name': name.trim(),
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  @override
  Future<void> renamePlaylist(int id, String name) async {
    await (await _db).update(
      'playlists',
      {'name': name.trim()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> deletePlaylist(int id) async {
    await (await _db).delete('playlists', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> addToPlaylist(int playlistId, String mediaId) async {
    await (await _db).insert('playlist_items', {
      'playlist_id': playlistId,
      'media_id': mediaId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  @override
  Future<void> removeFromPlaylist(int playlistId, String mediaId) async {
    await (await _db).delete(
      'playlist_items',
      where: 'playlist_id = ? AND media_id = ?',
      whereArgs: [playlistId, mediaId],
    );
  }

  @override
  Future<void> close() async {
    final database = await _opening;
    await database?.close();
    _opening = null;
  }
}
