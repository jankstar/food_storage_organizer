import 'dart:io';

import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/db/change_log.dart';
import 'package:food_storage_organizer/data/keys/device_key_loader.dart';
import 'package:food_storage_organizer/data/repositories/household_repository.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/data/repositories/product_repository.dart';
import 'package:food_storage_organizer/data/repositories/product_usage.dart';
import 'package:food_storage_organizer/data/repositories/settings_repository.dart';
import 'package:food_storage_organizer/data/repositories/shopping_repository.dart';
import 'package:food_storage_organizer/data/repositories/storage_location_repository.dart';
import 'package:food_storage_organizer/network/signaling/connect_policy.dart';

import '../drift/app_database/generated/schema.dart';
import '../support/memory_key_store.dart';

/// Written out, because these ids must never change (F-31).
const _defaultIds = [
  '5b0c7a10-3f1e-4c52-9d6a-0f50a0000001',
  '5b0c7a10-3f1e-4c52-9d6a-0f50a0000002',
  '5b0c7a10-3f1e-4c52-9d6a-0f50a0000003',
  '5b0c7a10-3f1e-4c52-9d6a-0f50a0000004',
  '5b0c7a10-3f1e-4c52-9d6a-0f50a0000005',
];

Future<List<String>> _locationIds(AppDatabase database) async => [
  for (final location in await StorageLocationRepository(
    database,
  ).watchAll().first)
    location.id,
];

void main() {
  test('the schema matches the stored one of this version', () async {
    // Fails after a change without new version, schema file and migration
    // (A-10).
    final verifier = SchemaVerifier(GeneratedHelper());
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    expect(GeneratedHelper.versions.last, database.schemaVersion);
    await verifier.migrateAndValidate(database, database.schemaVersion);

    for (final version in [1, 2, 3, 4]) {
      final stored = AppDatabase(await verifier.startAt(version));
      addTearDown(stored.close);
      await verifier.migrateAndValidate(stored, stored.schemaVersion);
    }
  });

  test('migration from version 1 keeps settings and change log', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(1);
    const deviceId = '3f2a0000-0000-4000-8000-000000000002';
    schema.rawDatabase
      ..execute(
        "INSERT INTO setting VALUES ('device_id', '$deviceId'), "
        "('connect_mode', 'button')",
      )
      ..execute(
        "INSERT INTO change VALUES ('$deviceId', 1, "
        "'001798216000123:00000:$deviceId', 'recipe', 'x', '{\"a\":1}')",
      )
      ..execute(
        "INSERT INTO field_clock VALUES ('recipe', 'x', 'a', "
        "'001798216000123:00000:$deviceId')",
      );
    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, database.schemaVersion);

    final settings = await SettingsRepository(database).load();
    expect(settings.deviceId, deviceId);
    expect(settings.connectMode, ConnectMode.button);
    final log = ChangeLog(database, deviceId: deviceId);
    final change = (await log.changesOf(deviceId)).single;
    expect(change.type, 'recipe');
    expect(change.fields, {'a': 1});
    expect(await database.select(database.fieldClocks).get(), hasLength(1));
    expect(await _locationIds(database), _defaultIds);

    // The log goes on where it was.
    await ProductRepository(
      database,
      log,
      usage: ShoppingProductUsage(database),
    ).create(const ProductDraft(name: 'Reis'));
    expect((await log.changesOf(deviceId)).map((c) => c.number), [1, 2]);
  });

  test('migration from version 2 keeps products', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(2);
    schema.rawDatabase
      ..execute(
        'INSERT INTO product (id, name, unit, min_stock, search_text) '
        "VALUES ('p', 'Äpfel', 'kg', 1500, 'apfel')",
      )
      ..execute(
        'INSERT INTO product_ean (ean, product_id) '
        "VALUES ('4006381333931', 'p')",
      );
    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, database.schemaVersion);

    final products = ProductRepository(
      database,
      ChangeLog(database, deviceId: 'a'),
      usage: ShoppingProductUsage(database),
    );
    final product = (await products.load('p'))!;
    expect(product.name, 'Äpfel');
    expect(product.minStock, 1500);
    expect(product.maxStock, isNull);
    expect(product.eans, {'4006381333931'});
    await products.update(
      'p',
      original: product,
      draft: const ProductDraft(
        name: 'Äpfel',
        unit: 'kg',
        minStock: 1500,
        maxStock: 3000,
        eans: {'4006381333931'},
      ),
    );
    expect((await products.load('p'))!.maxStock, 3000);
  });

  test('migration from version 3 keeps data and adds the list', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(3);
    schema.rawDatabase
      ..execute("INSERT INTO setting VALUES ('language', 'en')")
      ..execute(
        'INSERT INTO product '
        '(id, name, unit, max_stock, deleted, search_text) '
        "VALUES ('p', 'Mehl', 'g', 3000, 0, 'mehl'), "
        "('q', 'Reis', 'g', NULL, 1, 'reis')",
      );
    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);
    await verifier.migrateAndValidate(database, database.schemaVersion);
    expect((await SettingsRepository(database).load()).language.code, 'en');
    final log = ChangeLog(database, deviceId: 'a');
    final products = ProductRepository(
      database,
      log,
      usage: ShoppingProductUsage(database),
    );
    expect((await products.load('p'))!.maxStock, 3000);
    expect((await products.find('q'))!.isDeleted, isTrue);
    final shopping = ShoppingRepository(database, log, products);
    await shopping.addText('mehl');
    expect((await shopping.watch().first).single.productId, 'p');
  });

  test(
    'migration from version 4 keeps everything, adds the household',
    () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(4);
      const deviceId = '3f2a0000-0000-4000-8000-000000000002';
      schema.rawDatabase
        ..execute("INSERT INTO setting VALUES ('device_id', '$deviceId')")
        ..execute(
          'INSERT INTO product (id, name, unit, search_text) '
          "VALUES ('p', 'Reis', 'kg', 'reis')",
        )
        ..execute(
          'INSERT INTO product_ean (ean, product_id) '
          "VALUES ('4006381333931', 'p')",
        )
        ..execute(
          'INSERT INTO shopping_item '
          '(id, product_id, quantity, unit, status, added_by, added_at) '
          "VALUES ('i', 'p', 2000, 'kg', 'open', '$deviceId', 1)",
        )
        ..execute(
          "INSERT INTO change VALUES ('$deviceId', 1, "
          "'001798216000123:00000:$deviceId', 'product', 'p', '{\"a\":1}')",
        )
        ..execute(
          "INSERT INTO field_clock VALUES ('product', 'p', 'a', "
          "'001798216000123:00000:$deviceId')",
        );
      final tables = [
        'setting',
        'product',
        'product_ean',
        'shopping_item',
        'change',
        'field_clock',
      ];
      final before = {
        for (final table in tables)
          table: schema.rawDatabase.select('SELECT * FROM $table').toList(),
      };
      final database = AppDatabase(schema.newConnection());
      addTearDown(database.close);
      await verifier.migrateAndValidate(database, database.schemaVersion);
      for (final table in tables) {
        expect(before[table], isNotEmpty);
        expect(
          schema.rawDatabase.select('SELECT * FROM $table').toList(),
          before[table],
          reason: table,
        );
      }

      // The first start after the update creates a key and keeps the id (A-23).
      final settings = SettingsRepository(database);
      final keys = MemoryKeyStore();
      expect(await DeviceKeyLoader(settings, keys).load(), isNotNull);
      expect((await settings.load()).deviceId, deviceId);
      expect(keys.keys.keys, [deviceId]);
      final overview = await HouseholdRepository(
        database,
        ChangeLog(database, deviceId: deviceId),
        settings,
      ).overview();
      expect(overview.hasHousehold, isFalse);
      expect(overview.needsReadmission, isFalse);
    },
  );

  test('default locations: same ids, not logged, created once', () async {
    final directory = Directory.systemTemp.createTempSync('fso_test');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/test.sqlite');
    for (var i = 0; i < 2; i++) {
      final database = AppDatabase(NativeDatabase(file));
      expect(await _locationIds(database), _defaultIds);
      expect(await database.select(database.changes).get(), isEmpty);
      expect(await database.select(database.fieldClocks).get(), isEmpty);
      await database.close();
    }
  });

  test('a file of a newer version stays as it is', () async {
    final directory = Directory.systemTemp.createTempSync('fso_test');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/test.sqlite');
    final newer = AppDatabase(NativeDatabase(file));
    await newer.customStatement('PRAGMA user_version = 99');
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
