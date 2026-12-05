import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:vision_player/features/library/domain/media_item.dart';

class PhotoLibraryService {
  Future<PermissionState> requestVideoAccess() {
    return PhotoManager.requestPermissionExtend(
      requestOption: const PermissionRequestOption(
        androidPermission: AndroidPermission(
          type: RequestType.video,
          mediaLocation: false,
        ),
      ),
    );
  }

  Future<List<MediaItem>> scanVideos() async {
    final count = await PhotoManager.getAssetCount(type: RequestType.video);
    final items = <MediaItem>[];
    for (var start = 0; start < count; start += 100) {
      final assets = await PhotoManager.getAssetListRange(
        start: start,
        end: (start + 100).clamp(0, count),
        type: RequestType.video,
      );
      for (final asset in assets) {
        final title = (await asset.titleAsync).trim();
        items.add(
          MediaItem(
            id: 'device:${asset.id}',
            title: title.isEmpty ? 'Untitled video' : title,
            source: asset.id,
            kind: MediaKind.device,
            durationMs: asset.duration * 1000,
            width: asset.width,
            height: asset.height,
            sizeBytes: await asset.fileSize,
            folder: asset.relativePath ?? 'On this device',
            addedAt: asset.createDateTime.millisecondsSinceEpoch,
            modifiedAt:
                ((asset.modifiedDateSecond ?? asset.createDateSecond) ?? 0) *
                1000,
          ),
        );
      }
    }
    return items;
  }

  Future<AssetEntity?> assetFor(MediaItem media) {
    return AssetEntity.fromId(media.source);
  }

  Future<MediaItem> importFile(PlatformFile picked) async {
    final modifiedAt =
        (await picked.xFile.lastModified()).millisecondsSinceEpoch;
    final supportDirectory = await getApplicationSupportDirectory();
    final importDirectory = Directory(p.join(supportDirectory.path, 'videos'));
    await importDirectory.create(recursive: true);
    final safeName = p
        .basename(picked.name)
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');
    final uniqueName = '${DateTime.now().microsecondsSinceEpoch}_$safeName';
    final destination = File(p.join(importDirectory.path, uniqueName));
    final sink = destination.openWrite();
    try {
      await for (final chunk in picked.xFile.openRead()) {
        sink.add(chunk);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    final sizeBytes = await destination.length();
    final now = DateTime.now().millisecondsSinceEpoch;
    return MediaItem(
      id: 'file:${destination.path}',
      title: picked.name,
      source: destination.path,
      kind: MediaKind.file,
      sizeBytes: sizeBytes,
      folder: 'Imported',
      addedAt: now,
      modifiedAt: modifiedAt,
    );
  }
}
