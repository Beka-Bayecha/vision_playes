import 'package:vision_player/features/library/domain/media_item.dart';

class PlayerRouteArguments {
  const PlayerRouteArguments({
    required this.media,
    this.queue,
    this.startInAudioOnly = false,
  });

  final MediaItem media;
  final List<MediaItem>? queue;
  final bool startInAudioOnly;
}

class PlaybackQueue {
  PlaybackQueue._();

  static final instance = PlaybackQueue._();

  List<MediaItem> _items = [];
  final List<MediaItem> _pendingNext = [];
  String? _currentMediaId;

  List<MediaItem> get items => List.unmodifiable(_items);

  void setQueue(List<MediaItem> items, MediaItem current) {
    _items = [...items];
    if (!_items.any((item) => item.id == current.id)) {
      _items.insert(0, current);
    }
    if (_pendingNext.isNotEmpty) {
      final pendingIds = _pendingNext.map((item) => item.id).toSet();
      _items.removeWhere((item) => pendingIds.contains(item.id));
      final currentIndex = _items.indexWhere((item) => item.id == current.id);
      _items.insertAll(currentIndex + 1, _pendingNext);
      _pendingNext.clear();
    }
    _currentMediaId = current.id;
  }

  void addNext(MediaItem media) {
    if (_currentMediaId == null) {
      _pendingNext.removeWhere((item) => item.id == media.id);
      _pendingNext.add(media);
      return;
    }
    _items.removeWhere((item) => item.id == media.id);
    final currentIndex = _items.indexWhere(
      (item) => item.id == _currentMediaId,
    );
    if (currentIndex < 0) {
      _items.insert(0, media);
      return;
    }
    _items.insert(currentIndex + 1, media);
  }

  MediaItem? nextAfterCurrent() {
    final currentIndex = _items.indexWhere(
      (item) => item.id == _currentMediaId,
    );
    if (currentIndex < 0 || currentIndex + 1 >= _items.length) return null;
    final next = _items[currentIndex + 1];
    _currentMediaId = next.id;
    return next;
  }

  MediaItem? previousBeforeCurrent() {
    final currentIndex = _items.indexWhere(
      (item) => item.id == _currentMediaId,
    );
    if (currentIndex <= 0) return null;
    final previous = _items[currentIndex - 1];
    _currentMediaId = previous.id;
    return previous;
  }
}
