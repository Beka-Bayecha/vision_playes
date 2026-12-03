import 'dart:ui' show Rect;
import 'dart:io';

import 'package:share_plus/share_plus.dart';
import 'package:vision_player/features/library/data/photo_library_service.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

class MediaShareService {
  Future<void> share(MediaItem media, {Rect? sharePositionOrigin}) async {
    if (media.kind == MediaKind.stream) {
      await SharePlus.instance.share(
        ShareParams(
          title: media.title,
          text: media.source,
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
      return;
    }

    final File? file;
    if (media.kind == MediaKind.device) {
      final asset = await PhotoLibraryService().assetFor(media);
      file = await asset?.file;
    } else {
      file = File(media.source);
    }
    if (file == null || !await file.exists()) {
      throw StateError('This video file is no longer available to share.');
    }
    await shareFile(
      file,
      media.title,
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  Future<void> shareFile(
    File file,
    String title, {
    Rect? sharePositionOrigin,
  }) async {
    if (!await file.exists()) {
      throw StateError('The file is no longer available to share.');
    }
    await SharePlus.instance.share(
      ShareParams(
        title: title,
        files: [XFile(file.path)],
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }
}
