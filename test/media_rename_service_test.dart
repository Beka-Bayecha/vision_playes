import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:vision_player/features/library/data/media_rename_service.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

import 'support/memory_media_repository.dart';

void main() {
  test('renames imported files and updates their library source', () async {
    final directory = await Directory.current.createTemp('visionplay-rename-');
    addTearDown(() => directory.delete(recursive: true));
    final source = File(p.join(directory.path, 'original.mp4'));
    await source.writeAsBytes([1]);
    final media = MediaItem(
      id: 'imported-video',
      title: 'original.mp4',
      source: source.path,
      kind: MediaKind.file,
    );
    final repository = MemoryMediaRepository()..media[media.id] = media;

    await MediaRenameService().rename(repository, media, 'Renamed video');

    final renamed = File(p.join(directory.path, 'Renamed video.mp4'));
    expect(await source.exists(), isFalse);
    expect(await renamed.exists(), isTrue);
    expect(repository.media[media.id]?.title, 'Renamed video.mp4');
    expect(repository.media[media.id]?.source, renamed.path);
  });

  test('does not replace another file with the requested name', () async {
    final directory = await Directory.current.createTemp('visionplay-rename-');
    addTearDown(() => directory.delete(recursive: true));
    final source = File(p.join(directory.path, 'original.mp4'));
    final existing = File(p.join(directory.path, 'Taken.mp4'));
    await source.writeAsBytes([1]);
    await existing.writeAsBytes([2]);
    final media = MediaItem(
      id: 'imported-video',
      title: 'original.mp4',
      source: source.path,
      kind: MediaKind.file,
    );
    final repository = MemoryMediaRepository()..media[media.id] = media;

    await expectLater(
      MediaRenameService().rename(repository, media, 'Taken'),
      throwsA(isA<StateError>()),
    );

    expect(await source.exists(), isTrue);
    expect(await existing.readAsBytes(), [2]);
    expect(repository.media[media.id]?.source, source.path);
  });
}
