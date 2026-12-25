import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/db/change_log.dart';
import 'package:food_storage_organizer/sync_core/timestamp.dart';

import '../support/databases.dart';

const _device = 'device-b';

void main() {
  late AppDatabase database;
  late ChangeLog log;
  late DateTime now;

  ChangeLog createLog() =>
      ChangeLog(database, deviceId: _device, now: () => now);

  /// Stands for the current state, as long as there are no domain tables.
  Future<void> createItems() => database.customStatement(
    'CREATE TABLE IF NOT EXISTS item (id TEXT PRIMARY KEY, name TEXT)',
  );

  Future<void> writeItem(String id, String name) => log.write((record) async {
    await database.customStatement(
      'INSERT OR REPLACE INTO item VALUES (?, ?)',
      [id, name],
    );
    record(type: 'item', objectId: id, fields: {'name': name});
  });

  Future<Map<String, String>> items() async => {
    for (final row in await database.customSelect('SELECT * FROM item').get())
      row.read<String>('id'): row.read<String>('name'),
  };

  Future<List<int>> numbers() async => [
    for (final change in await log.changesOf(_device)) change.number,
  ];

  setUp(() async {
    now = DateTime.fromMillisecondsSinceEpoch(1798216000123);
    database = memoryDatabase();
    log = createLog();
    await createItems();
  });

  tearDown(() => database.close());

  test('writes state, log and field clocks together', () async {
    final result = await log.write((record) async {
      record(type: 'item', objectId: '1', fields: {'name': 'Öl', 'n': 2});
      record(type: 'item', objectId: '2', fields: {'name': null});
      return 'done';
    });
    expect(result, 'done');
    final changes = await log.changesOf(_device);
    expect(changes.map((c) => c.toJson()), [
      {
        'dev': _device,
        'nr': 1,
        'ts': '001798216000123:00000:$_device',
        'type': 'item',
        'id': '1',
        'fields': {'name': 'Öl', 'n': 2},
      },
      {
        'dev': _device,
        'nr': 2,
        'ts': '001798216000123:00001:$_device',
        'type': 'item',
        'id': '2',
        'fields': {'name': null},
      },
    ]);

    now = now.add(const Duration(seconds: 1));
    await log.write((record) async {
      record(type: 'item', objectId: '1', fields: {'n': 3});
    });
    final clocks = {
      for (final row in await database.select(database.fieldClocks).get())
        '${row.type} ${row.objectId} ${row.field}': row.ts,
    };
    expect(clocks, {
      'item 1 name': '001798216000123:00000:$_device',
      'item 1 n': '001798216001123:00000:$_device',
      'item 2 name': '001798216000123:00001:$_device',
    });
  });

  test('a failure leaves neither state nor log, and no gap', () async {
    await writeItem('1', 'Reis');
    await expectLater(
      log.write((record) async {
        await database.customStatement("INSERT INTO item VALUES ('2', 'x')");
        record(type: 'item', objectId: '2', fields: {'name': 'x'});
        throw const FormatException();
      }),
      throwsFormatException,
    );
    expect(await items(), {'1': 'Reis'});
    expect(await numbers(), [1]);

    // The log itself fails after the state was written.
    await database.customStatement(
      'CREATE TRIGGER fail BEFORE INSERT ON field_clock '
      "BEGIN SELECT RAISE(ABORT, 'full'); END",
    );
    await expectLater(writeItem('2', 'x'), throwsA(isA<SqliteException>()));
    expect(await items(), {'1': 'Reis'});
    expect(await numbers(), [1]);

    await database.customStatement('DROP TRIGGER fail');
    await writeItem('2', 'Mehl');
    expect(await items(), {'1': 'Reis', '2': 'Mehl'});
    expect(await numbers(), [1, 2]);
  });

  test('simultaneous writes get numbers without gaps', () async {
    final results = await Future.wait([
      for (var i = 0; i < 50; i++)
        (i % 7 == 3
                ? log.write<void>((record) async {
                    record(type: 'item', objectId: '$i', fields: {'name': ''});
                    await Future<void>.delayed(Duration.zero);
                    throw StateError('failed');
                  })
                : writeItem('$i', 'item $i'))
            .then((_) => true, onError: (_) => false),
    ]);
    final succeeded = results.where((ok) => ok).length;
    expect(succeeded, 43);
    expect(await numbers(), List.generate(succeeded, (i) => i + 1));
    expect(await items(), hasLength(succeeded));
    final stamps = [
      for (final change in await log.changesOf(_device)) '${change.timestamp}',
    ];
    expect([...stamps]..sort(), stamps);
    expect(stamps.toSet(), hasLength(succeeded));
  });

  test('without a recorded change, the log stays empty', () async {
    await log.write((_) async {});
    expect(await numbers(), isEmpty);
  });

  test('incomplete or late records are refused', () async {
    late RecordChange late_;
    await log.write((record) async => late_ = record);
    expect(
      () => late_(type: 'item', objectId: '1', fields: {'a': 1}),
      throwsStateError,
    );
    for (final (type, id, fields) in [
      ('', '1', {'a': 1}),
      ('item', '', {'a': 1}),
      ('item', '1', <String, Object?>{}),
    ]) {
      await expectLater(
        log.write(
          (record) async => record(type: type, objectId: id, fields: fields),
        ),
        throwsArgumentError,
      );
    }
    expect(await numbers(), isEmpty);
  });

  test(
    'other devices have their own numbers but count for the clock',
    () async {
      final ahead = Timestamp(
        now.millisecondsSinceEpoch + 60000,
        4,
        'device-a',
      );
      await database
          .into(database.changes)
          .insert(
            ChangesCompanion.insert(
              deviceId: 'device-a',
              nr: 17,
              ts: '$ahead',
              type: 'item',
              objectId: '1',
              fields: '{"name":"x"}',
            ),
          );
      await writeItem('1', 'y');
      final change = (await log.changesOf(_device)).single;
      expect(change.number, 1);
      expect(change.timestamp, Timestamp(ahead.millis, 5, _device));
    },
  );

  test('continues after closing and opening the file', () async {
    await database.close();
    final directory = Directory.systemTemp.createTempSync('fso_test');
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/test.sqlite');

    database = AppDatabase(NativeDatabase(file));
    log = createLog();
    await createItems();
    await writeItem('1', 'Reis');
    await writeItem('2', 'Mehl');
    await database.close();

    // The system clock was set back in the meantime.
    now = now.subtract(const Duration(days: 1));
    database = AppDatabase(NativeDatabase(file));
    log = createLog();
    await writeItem('3', 'Salz');
    expect(await items(), hasLength(3));
    expect(await numbers(), [1, 2, 3]);
    final last = (await log.changesOf(_device)).last;
    expect(last.timestamp, Timestamp(1798216000123, 2, _device));
  });
}
