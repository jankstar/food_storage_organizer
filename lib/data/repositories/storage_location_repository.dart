import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../db/default_locations.dart';

class StorageLocation {
  const StorageLocation({required this.id, required this.name});

  final String id;
  final String name;

  /// Symbol code of a location of the first start that still has its original
  /// name. Such a name is translated.
  String? get defaultSymbol {
    for (final location in defaultLocations) {
      if (location.id == id && location.name == name) return location.symbol;
    }
    return null;
  }
}

/// Reads the storage locations. Editing them follows in stage 4.
class StorageLocationRepository {
  StorageLocationRepository(this._database);

  final AppDatabase _database;

  Stream<List<StorageLocation>> watchAll() =>
      (_database.select(_database.storageLocations)
            ..where((l) => l.deleted.not())
            ..orderBy([
              (l) => OrderingTerm.asc(l.position),
              (l) => OrderingTerm.asc(l.id),
            ]))
          .map((row) => StorageLocation(id: row.id, name: row.name))
          .watch();
}
