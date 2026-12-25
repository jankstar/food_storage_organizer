import 'dart:io';

import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';

import '../drift/app_database/generated/schema.dart';

void main() {
  test('the schema matches the stored one of this version', () async {
    // Fails after a change without new version, schema file and migration
    // (A-10).
    final verifier = SchemaVerifier(GeneratedHelper());
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    expect(GeneratedHelper.versions.last, database.schemaVersion);
    await verifier.migrateAndValidate(database, database.schemaVersion);

    final stored = AppDatabase(await verifier.startAt(1));
    addTearDown(stored.close);
    await verifier.migrateAndValidate(stored, stored.schemaVersion);
  });

  test('a file of a newer version stays as it is', () async {
    final directory = Directory.systemTemp.createTempSync('fso_test');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/test.sqlite');
    final newer = AppDatabase(NativeDatabase(file));
    await newer.customStatement('PRAGMA user_version = 2');
    await newer.close();
    final before = file.readAsBytesSync();

    final database = AppDatabase(NativeDatabase(file));
    await expectLater(
      database.select(database.settings).get(),
      throwsA(isA<UnsupportedSchemaException>()),
    );
    await database.close();
    expect(file.readAsBytesSync(), before);
  });
}
