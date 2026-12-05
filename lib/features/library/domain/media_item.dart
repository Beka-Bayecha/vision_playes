enum MediaKind { device, file, stream }

class MediaItem {
  const MediaItem({
    required this.id,
    required this.title,
    required this.source,
    required this.kind,
    this.durationMs = 0,
    this.width = 0,
    this.height = 0,
    this.sizeBytes = 0,
    this.folder = '',
    this.addedAt = 0,
    int? modifiedAt,
    this.positionMs = 0,
    this.lastPlayedAt,
    this.isFavorite = false,
  }) : modifiedAt = modifiedAt ?? addedAt;

  final String id;
  final String title;
  final String source;
  final MediaKind kind;
  final int durationMs;
  final int width;
  final int height;
  final int sizeBytes;
  final String folder;
  final int addedAt;
  final int modifiedAt;
  final int positionMs;
  final int? lastPlayedAt;
  final bool isFavorite;

  bool get isResumable => positionMs > 0 && positionMs < durationMs;

  MediaItem copyWith({
    String? title,
    String? source,
    int? durationMs,
    int? width,
    int? height,
    int? sizeBytes,
    String? folder,
    int? addedAt,
    int? modifiedAt,
    int? positionMs,
    int? lastPlayedAt,
    bool? isFavorite,
  }) {
    return MediaItem(
      id: id,
      title: title ?? this.title,
      source: source ?? this.source,
      kind: kind,
      durationMs: durationMs ?? this.durationMs,
      width: width ?? this.width,
      height: height ?? this.height,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      folder: folder ?? this.folder,
      addedAt: addedAt ?? this.addedAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      positionMs: positionMs ?? this.positionMs,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  Map<String, Object?> toRow() => {
    'id': id,
    'title': title,
    'source': source,
    'kind': kind.name,
    'duration_ms': durationMs,
    'width': width,
    'height': height,
    'size_bytes': sizeBytes,
    'folder': folder,
    'added_at': addedAt,
    'modified_at': modifiedAt,
    'position_ms': positionMs,
    'last_played_at': lastPlayedAt,
    'is_favorite': isFavorite ? 1 : 0,
  };

  factory MediaItem.fromRow(Map<String, Object?> row) => MediaItem(
    id: row['id']! as String,
    title: row['title']! as String,
    source: row['source']! as String,
    kind: MediaKind.values.byName(row['kind']! as String),
    durationMs: row['duration_ms'] as int? ?? 0,
    width: row['width'] as int? ?? 0,
    height: row['height'] as int? ?? 0,
    sizeBytes: row['size_bytes'] as int? ?? 0,
    folder: row['folder'] as String? ?? '',
    addedAt: row['added_at'] as int? ?? 0,
    modifiedAt: row['modified_at'] as int? ?? row['added_at'] as int? ?? 0,
    positionMs: row['position_ms'] as int? ?? 0,
    lastPlayedAt: row['last_played_at'] as int?,
    isFavorite: row['is_favorite'] == 1,
  );
}

class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.createdAt,
    this.videoCount = 0,
  });

  final int id;
  final String name;
  final int createdAt;
  final int videoCount;

  factory Playlist.fromRow(Map<String, Object?> row) => Playlist(
    id: row['id']! as int,
    name: row['name']! as String,
    createdAt: row['created_at']! as int,
    videoCount: row['video_count'] as int? ?? 0,
  );
}
