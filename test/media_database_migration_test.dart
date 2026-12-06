import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:vision_player/data/media_database_migration.dart';

void main() {
  test('migrates the legacy database and SQLite sidecars', () async {
    final directory = await Directory.systemTemp.createTemp(
      'vido-db-migration-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final oldPath = p.join(
      directory.path,
      MediaDatabaseMigration.legacyDatabaseName,
    );
    await File(oldPath).writeAsBytes([1, 2, 3]);
    await File('$oldPath-wal').writeAsBytes([4, 5]);
    await File('$oldPath-shm').writeAsBytes([6, 7]);

    await const MediaDatabaseMigration().migrate(directory.path);

    final newPath = p.join(directory.path, MediaDatabaseMigration.databaseName);
    expect(await File(newPath).readAsBytes(), [1, 2, 3]);
    expect(await File('$newPath-wal').readAsBytes(), [4, 5]);
    expect(await File('$newPath-shm').readAsBytes(), [6, 7]);
    expect(await File(oldPath).exists(), isFalse);
    expect(await File('$oldPath-wal').exists(), isFalse);
    expect(await File('$oldPath-shm').exists(), isFalse);
  });
}
