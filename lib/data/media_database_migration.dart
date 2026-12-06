import 'dart:io';

import 'package:path/path.dart' as p;

class MediaDatabaseMigration {
  const MediaDatabaseMigration();

  static const legacyDatabaseName = 'visionplay.db';
  static const databaseName = 'vido.db';

  Future<void> migrate(String directoryPath) async {
    final oldPath = p.join(directoryPath, legacyDatabaseName);
    final newPath = p.join(directoryPath, databaseName);
    if (await File(newPath).exists() || !await File(oldPath).exists()) return;

    for (final suffix in ['-wal', '-shm']) {
      final oldSidecar = File('$oldPath$suffix');
      final newSidecar = File('$newPath$suffix');
      if (await oldSidecar.exists() && !await newSidecar.exists()) {
        await oldSidecar.rename(newSidecar.path);
      }
    }
    await File(oldPath).rename(newPath);
  }
}
