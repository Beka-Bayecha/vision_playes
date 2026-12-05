import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:vision_player/data/media_repository.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

class MediaRenameService {
  Future<void> rename(
    MediaRepository repository,
    MediaItem media,
    String requestedTitle,
  ) async {
    final title = requestedTitle.trim();
    if (title.isEmpty) throw ArgumentError('A video name is required.');

    if (media.kind != MediaKind.file) {
      await repository.renameMedia(media.id, title);
      return;
    }

    final source = File(media.source);
    if (!await source.exists()) {
      throw StateError('This video file is no longer available.');
    }
    final extension = p.extension(source.path);
    final baseName = p
        .basenameWithoutExtension(p.basename(title))
        .replaceAll(RegExp(r'[<>:"/\\|?*\u0000-\u001f]'), '_')
        .trim();
    if (baseName.isEmpty) {
      throw ArgumentError('Enter a valid video name.');
    }

    final fileName = '$baseName$extension';
    if (p.basename(source.path).toLowerCase() == fileName.toLowerCase()) {
      await repository.renameMedia(media.id, fileName);
      return;
    }

    final destinationPath = p.join(p.dirname(source.path), fileName);
    if (await File(destinationPath).exists()) {
      throw StateError('A video with that name already exists.');
    }

    final renamedFile = await source.rename(destinationPath);
    try {
      await repository.upsertMedia(
        media.copyWith(title: fileName, source: renamedFile.path),
      );
    } catch (_) {
      await renamedFile.rename(source.path);
      rethrow;
    }
  }
}
