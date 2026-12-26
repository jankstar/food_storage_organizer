import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/db/database_backup.dart';

import '../support/databases.dart';

void main() {
  late Directory folder;
  late AppDatabase database;
  late DateTime now;
  late DatabaseBackup backup;
  setUp(() async {
    // A quote in the path must not matter.
    folder = Directory.systemTemp.createTempSync("fso's test");
    folder = Directory(folder.resolveSymbolicLinksSync());
    now = DateTime.utc(2026, 12, 26, 9);
    database = AppDatabase(NativeDatabase(File('${folder.path}/test.sqlite')));
    backup = DatabaseBackup(database, now: () => now);
    addTearDown(() async {
      await database.close();
      folder.deleteSync(recursive: true);
    });
  });

  Future<void> add(String id) => database
      .into(database.products)
      .insert(
        ProductsCompanion.insert(
          id: id,
          name: id,
          unit: 'kg',
          searchText: id,
          minStock: const Value(1500),
        ),
      );

  test('a complete copy that opens like the original (A-15)', () async {
    await add('a');
    final file = await backup.create();
    await add('b');
    expect(file.parent.path, folder.path);
    final copy = AppDatabase(NativeDatabase(file));
    addTearDown(copy.close);
    final version = await copy.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), database.schemaVersion);
    final check = await copy.customSelect('PRAGMA integrity_check').getSingle();
    expect(check.read<String>('integrity_check'), 'ok');
    expect((await copy.select(copy.products).get()).map((p) => p.id), ['a']);
    expect(await copy.select(copy.storageLocations).get(), hasLength(5));
  });

  test('consistent while the database is in use', () async {
    // Both rows or none belong to the state of the copy.
    final writing = [
      for (var i = 0; i < 20; i++)
        database.transaction(() async {
          await add('a$i');
          await Future<void>.delayed(const Duration(milliseconds: 1));
          await add('b$i');
        }),
    ];
    final files = [for (var i = 0; i < 3; i++) await backup.create()];
    await Future.wait(writing);
    expect({for (final file in files) file.path}, hasLength(3));
    for (final file in files) {
      final copy = AppDatabase(NativeDatabase(file));
      final ids = [
        for (final row in await copy.select(copy.products).get()) row.id,
      ];
      await copy.close();
      expect(ids.where((id) => id.startsWith('a')).length * 2, ids.length);
    }
  });

  test('a failure leaves no copy behind', () async {
    await add('a');
    await Process.run('chmod', ['555', folder.path]);
    try {
      await expectLater(backup.create(), throwsA(anything));
    } finally {
      await Process.run('chmod', ['755', folder.path]);
    }
    expect(folder.listSync(), hasLength(1));
    final memory = memoryDatabase();
    addTearDown(memory.close);
    await expectLater(
      DatabaseBackup(memory).create(),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('the last three stay', () async {
    final files = <File>[];
    for (var i = 0; i < 5; i++) {
      now = now.add(const Duration(hours: 1));
      files.add(await backup.create());
    }
    final other = File('${folder.path}/other.sqlite.backup-1')
      ..writeAsStringSync('x');
    await backup.prune();
    expect(files.map((f) => f.existsSync()), [false, false, true, true, true]);
    expect(other.existsSync(), isTrue);
    expect(await database.select(database.settings).get(), isEmpty);
  });
}
