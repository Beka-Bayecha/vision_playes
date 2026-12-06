import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vision_player/features/library/data/media_delete_service.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

import 'support/memory_media_repository.dart';

void main() {
  test('deletes an imported video and its library record', () async {
    final temporaryDirectory = await Directory.systemTemp.createTemp(
      'visionplay-delete-',
    );
    addTearDown(() => temporaryDirectory.delete(recursive: true));
    final file = File(
      '${temporaryDirectory.path}${Platform.pathSeparator}clip.mp4',
    );
    await file.writeAsBytes([1, 2, 3]);
    final media = MediaItem(
      id: 'file:${file.path}',
      title: 'Clip to delete.mp4',
      source: file.path,
      kind: MediaKind.file,
    );
    final repository = MemoryMediaRepository()..media[media.id] = media;

    await MediaDeleteService().delete(repository, media);

    expect(await file.exists(), isFalse);
    expect(repository.media.containsKey(media.id), isFalse);
  });
}
