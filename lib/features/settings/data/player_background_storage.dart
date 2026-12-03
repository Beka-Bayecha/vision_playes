import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class PlayerBackgroundStorage {
  static const _supportedExtensions = {
    '.bmp',
    '.gif',
    '.jpeg',
    '.jpg',
    '.png',
    '.webp',
  };

  Future<String> save(PlatformFile picked) async {
    final extension = p.extension(picked.name).toLowerCase();
    if (!_supportedExtensions.contains(extension)) {
      throw FormatException(
        'Choose a JPG, PNG, GIF, BMP, or WebP image.',
        picked.name,
      );
    }

    final supportDirectory = await getApplicationSupportDirectory();
    final directory = Directory(
      p.join(supportDirectory.path, 'player_backgrounds'),
    );
    await directory.create(recursive: true);
    final file = File(
      p.join(
        directory.path,
        'background_${DateTime.now().microsecondsSinceEpoch}$extension',
      ),
    );
    final sink = file.openWrite();
    try {
      await for (final chunk in picked.xFile.openRead()) {
        sink.add(chunk);
      }
      await sink.flush();
    } catch (_) {
      await sink.close();
      if (await file.exists()) await file.delete();
      rethrow;
    }
    await sink.close();
    return file.path;
  }

  Future<void> delete(String? path) async {
    if (path == null) return;
    final supportDirectory = await getApplicationSupportDirectory();
    final backgroundDirectory = p.normalize(
      p.join(supportDirectory.path, 'player_backgrounds'),
    );
    final file = File(p.normalize(path));
    if (p.equals(p.dirname(file.path), backgroundDirectory) &&
        await file.exists()) {
      await file.delete();
    }
  }
}
