import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'app_database.steps.dart';
import 'default_locations.dart';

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

/// Products. The columns, except [searchText], have the names of the fields in
/// the change log.
@DataClassName('ProductRow')
class Products extends Table {
  @override
  String get tableName => 'product';

  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Codes of newer versions are kept, like those of the units.
  TextColumn get category => text().nullable()();
  TextColumn get unit => text()();

  /// Quantities in thousandths (F-02).
  IntColumn get packageQuantity => integer().nullable()();
  TextColumn get packageUnit => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  IntColumn get minStock => integer().nullable()();
  IntColumn get maxStock => integer().nullable()();

  /// Whether the product is put into storage at all.
  BoolColumn get stocked => boolean().withDefault(const Constant(true))();
  TextColumn get defaultLocationId => text().nullable()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  /// Prepared name for searching and sorting (B-30). Local, never in the log.
  TextColumn get searchText => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  bool get isStrict => true;
}

/// Entries of the shopping list. The columns have the names of the fields in
/// the change log.
@DataClassName('ShoppingItemRow')
@TableIndex(name: 'shopping_item_product', columns: {#productId})
@TableIndex(name: 'shopping_item_status', columns: {#status})
class ShoppingItems extends Table {
  @override
  String get tableName => 'shopping_item';

  TextColumn get id => text()();

  /// Null for a simple entry, which has a text instead.
  TextColumn get productId => text().nullable()();
  TextColumn get itemText => text().named('text').nullable()();

  /// In thousandths (F-02).
  IntColumn get quantity => integer()();
  TextColumn get unit => text()();
  TextColumn get note => text().nullable()();

  /// Code of a `ShoppingStatus`.
  TextColumn get status => text()();

  /// Id of the device.
  TextColumn get addedBy => text()();

  /// Milliseconds since 1970, UTC.
  IntColumn get addedAt => integer()();
  IntColumn get completedAt => integer().nullable()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  bool get isStrict => true;
}

/// Which product an EAN belongs to (F-11).
@DataClassName('ProductEanRow')
@TableIndex(name: 'product_ean_product', columns: {#productId})
class ProductEans extends Table {
  @override
  String get tableName => 'product_ean';

  TextColumn get ean => text()();
  TextColumn get productId => text()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {ean};

  @override
  bool get isStrict => true;
}

@DataClassName('StorageLocationRow')
class StorageLocations extends Table {
  @override
  String get tableName => 'storage_location';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get symbol => text()();
  IntColumn get position => integer()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  bool get isStrict => true;
}

/// Members of the household. The columns have the names of the fields in the
/// change log.
@DataClassName('MemberRow')
class Members extends Table {
  @override
  String get tableName => 'member';

  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Code of a `MemberColor`. Codes of newer versions are kept.
  TextColumn get color => text()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  bool get isStrict => true;
}

/// Devices of the household. The columns have the names of the fields in the
/// change log. Member, name and platform are null for a device that is only
/// known from its certificate (S-06).
@DataClassName('DeviceRow')
class Devices extends Table {
  @override
  String get tableName => 'device';

  TextColumn get id => text()();
  TextColumn get memberId => text().nullable()();
  TextColumn get name => text().nullable()();

  /// `ios` or `macos`.
  TextColumn get platform => text().nullable()();

  /// In base64.
  TextColumn get publicKey => text()();

  /// Signed certificate as JSON (S-28).
  TextColumn get certificate => text()();

  /// Id of the device that admitted it.
  TextColumn get addedBy => text()();

  /// Excluded from the household (S-07).
  BoolColumn get removed => boolean().withDefault(const Constant(false))();

  /// Belongs to an earlier household (A-23).
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  bool get isStrict => true;
}

/// The household of this device, at most one row. Local, never in the change
/// log. The private key is not here but in the keychain (A-21).
@DataClassName('HouseholdRow')
class Households extends Table {
  @override
  String get tableName => 'household';

  TextColumn get id => text()();
  TextColumn get founderId => text()();

  /// In base64.
  TextColumn get founderKey => text()();

  /// Certificates from this device to the founder as JSON list (S-48).
  TextColumn get chain => text()();

  @override
  Set<Column> get primaryKey => {id};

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
      'Unsupported schema version $found (expected: $supported)';
}

@DriftDatabase(
  tables: [
    Changes,
    FieldClocks,
    Settings,
    Products,
    ProductEans,
    StorageLocations,
    ShoppingItems,
    Members,
    Devices,
    Households,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  UnsupportedSchemaException? _schemaError;

  /// Set if this is why the database cannot be opened. The error of the query
  /// itself is wrapped on its way through the background isolate.
  UnsupportedSchemaException? get schemaError => _schemaError;

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => _changeSchema(schemaVersion, () async {
      await m.createAll();
      await insertDefaultLocations();
    }),
    onUpgrade: (m, from, to) async {
      // Also called for files of a newer version. Without the error, drift
      // would go on and overwrite their version number (A-13).
      if (from > to) throw _schemaError = UnsupportedSchemaException(from, to);
      await _changeSchema(
        to,
        () => m.runMigrationSteps(
          from: from,
          to: to,
          steps: migrationSteps(
            from1To2: (m, schema) async {
              await m.createTable(schema.product);
              await m.createTable(schema.productEan);
              await m.createIndex(schema.productEanProduct);
              await m.createTable(schema.storageLocation);
              await insertDefaultLocations();
            },
            from2To3: (m, schema) =>
                m.addColumn(schema.product, schema.product.maxStock),
            from3To4: (m, schema) async {
              await m.createTable(schema.shoppingItem);
              await m.createIndex(schema.shoppingItemProduct);
              await m.createIndex(schema.shoppingItemStatus);
            },
            from4To5: (m, schema) async {
              await m.createTable(schema.member);
              await m.createTable(schema.device);
              await m.createTable(schema.household);
            },
          ),
        ),
      );
    },
  );

  /// Changes the tables and the version number together, so that a crash in
  /// between leaves the old state.
  Future<void> _changeSchema(int version, Future<void> Function() action) =>
      transaction(() async {
        await action();
        await customStatement('PRAGMA user_version = $version');
      });

  /// Not in the change log, so that these names never replace a new one of
  /// another device (F-31).
  Future<void> insertDefaultLocations() async {
    // Plain SQL, because migrations run on the tables of an older version.
    for (final (position, location) in defaultLocations.indexed) {
      await customStatement(
        'INSERT OR IGNORE INTO storage_location (id, name, symbol, position) '
        'VALUES (?, ?, ?, ?)',
        [location.id, location.name, location.symbol, position],
      );
    }
  }
}

/// Opens the database file in "Application Support" (A-12), on a background
/// isolate. Errors show up with the first query.
QueryExecutor openDatabaseFile() => driftDatabase(
  name: 'food_storage',
  native: const DriftNativeOptions(
    databaseDirectory: getApplicationSupportDirectory,
  ),
);
