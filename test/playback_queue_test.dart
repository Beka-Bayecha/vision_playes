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
    final session = queue.beginPlaybackSession();

    queue.addNext(insertedNext);

    expect(queue.nextAfterCurrent()?.id, insertedNext.id);
    queue.endPlaybackSession(session);
  });

  test(
    'play-next survives leaving the player and outranks normal queue order',
    () {
      final previousCurrent = _item('previous-current');
      final previousNext = _item('previous-next');
      queue.setQueue([previousCurrent, previousNext], previousCurrent);
      final previousSession = queue.beginPlaybackSession();
      queue.endPlaybackSession(previousSession);

      final markedNext = _item('marked-next');
      queue.addNext(markedNext);

      final current = _item('new-current');
      final normalNext = _item('normal-next');
      queue.setQueue([current, normalNext, markedNext], current);

      expect(queue.nextAfterCurrent()?.id, markedNext.id);
    },
  );

  test('previous returns the item before the current video', () {
    final previous = _item('previous');
    final current = _item('current');
    final next = _item('next');
    queue.setQueue([previous, current, next], current);

    expect(queue.previousBeforeCurrent()?.id, previous.id);
    expect(queue.nextAfterCurrent()?.id, current.id);
  });
}
