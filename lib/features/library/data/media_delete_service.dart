import 'dart:io';

import 'package:photo_manager/photo_manager.dart';
import 'package:vision_player/data/media_repository.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

class MediaDeleteService {
  Future<void> delete(MediaRepository repository, MediaItem media) async {
    switch (media.kind) {
      case MediaKind.device:
        final deleted = await PhotoManager.editor.deleteWithIds([
          media.source,
        ]);
        if (!deleted.contains(media.source)) {
          throw StateError('The video was not deleted from your device.');
        }
        break;
      case MediaKind.file:
        final file = File(media.source);
        if (await file.exists()) await file.delete();
        break;
      case MediaKind.stream:
        break;
    }

    await repository.deleteMedia(media.id);
  }
}
