import 'package:flutter_test/flutter_test.dart';
import 'package:vision_player/features/library/domain/media_item.dart';
import 'package:vision_player/features/player/domain/player_route_args.dart';

MediaItem _item(String id) =>
    MediaItem(id: id, title: id, source: id, kind: MediaKind.file);

void main() {
  final queue = PlaybackQueue.instance;

  test('queued-next items survive until a playback queue is initialized', () {
    final queued = _item('queued-before-playback');
    final current = _item('current-after-queue');
    queue.addNext(queued);

    queue.setQueue([current], current);

    expect(queue.nextAfterCurrent()?.id, queued.id);
  });

  test('play-next is inserted directly after the currently playing item', () {
    final current = _item('current-active');
    final existingNext = _item('existing-next');
    final insertedNext = _item('inserted-next');
    queue.setQueue([current, existingNext], current);

    queue.addNext(insertedNext);

    expect(queue.nextAfterCurrent()?.id, insertedNext.id);
  });

  test('previous returns the item before the current video', () {
    final previous = _item('previous');
    final current = _item('current');
    final next = _item('next');
    queue.setQueue([previous, current, next], current);

    expect(queue.previousBeforeCurrent()?.id, previous.id);
    expect(queue.nextAfterCurrent()?.id, current.id);
  });
}
