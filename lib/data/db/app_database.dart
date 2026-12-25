import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// Change log of all devices. Entries are only added (A-11).
@DataClassName('ChangeRow')
@TableIndex(name: 'change_ts', columns: {#ts})
class Changes extends Table {
  @override
  String get tableName => 'change';

  TextColumn get deviceId => text()();
  IntColumn get nr => integer()();
  TextColumn get ts => text()();
  TextColumn get type => text()();
  TextColumn get objectId => text()();

  /// New values as JSON object.
  TextColumn get fields => text()();

  @override
  Set<Column> get primaryKey => {deviceId, nr};

  @override
  bool get isStrict => true;
}

/// Latest timestamp per object and field, the basis of the conflict rules.
@DataClassName('FieldClockRow')
class FieldClocks extends Table {
  @override
  String get tableName => 'field_clock';

  TextColumn get type => text()();
  TextColumn get objectId => text()();
  TextColumn get field => text()();
  TextColumn get ts => text()();

  @override
  Set<Column> get primaryKey => {type, objectId, field};

  @override
  bool get isStrict => true;
}

/// Settings of this device. Not synchronized.
@DataClassName('SettingRow')
class Settings extends Table {
  @override
  String get tableName => 'setting';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};

  @override
  bool get isStrict => true;
}

/// The file has a schema this version of the app cannot handle, most likely
/// because a newer version has written it.
class UnsupportedSchemaException implements Exception {
  const UnsupportedSchemaException(this.found, this.supported);

  final int found;
  final int supported;

  @override
  String toString() =>
      'Datenbankversion $found wird nicht unterstützt (erwartet: $supported)';
}

@DriftDatabase(tables: [Changes, FieldClocks, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // Also called for files of a newer version. Without the error, drift would
    // go on and overwrite their version number (A-13).
    onUpgrade: (_, from, to) async =>
        throw UnsupportedSchemaException(from, to),
  );
}

/// Opens the database file in "Application Support" (A-12), on a background
/// isolate. Errors show up with the first query.
QueryExecutor openDatabaseFile() => driftDatabase(
  name: 'food_storage',
  native: const DriftNativeOptions(
    databaseDirectory: getApplicationSupportDirectory,
  ),
);
