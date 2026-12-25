import 'dart:convert';

import 'package:drift/drift.dart';

import '../../sync_core/change.dart';
import '../../sync_core/hybrid_clock.dart';
import '../../sync_core/timestamp.dart';
import 'app_database.dart';

/// Notes the new values of some fields of an object for the change log.
typedef RecordChange = void Function({
  required String type,
  required String objectId,
  required Map<String, Object?> fields,
});

/// The only way to write synchronized data (A-02). Current state, change log
/// and field clocks change together or not at all.
class ChangeLog {
  ChangeLog(this._database, {required this.deviceId, this._now = DateTime.now});

  final AppDatabase _database;
  final String deviceId;
  final DateTime Function() _now;
  HybridClock? _clock;

  /// Runs [action] in a transaction. It changes the current state and calls
  /// its argument for every object it has changed. If it fails, nothing is
  /// written.
  Future<T> write<T>(Future<T> Function(RecordChange record) action) =>
      _database.transaction(() async {
        final recorded = <({String type, String objectId, String fields})>[];
        final names = <List<String>>[];
        var isOpen = true;
        final result = await action(({
          required type,
          required objectId,
          required fields,
        }) {
          if (!isOpen) throw StateError('The transaction is over');
          if (type.isEmpty || objectId.isEmpty || fields.isEmpty) {
            throw ArgumentError('Type, object id and fields are required');
          }
          // Encoded at once, so that later changes of the map do not matter.
          recorded.add((
            type: type,
            objectId: objectId,
            fields: jsonEncode(fields),
          ));
          names.add(fields.keys.toList());
        });
        isOpen = false;
        if (recorded.isEmpty) return result;

        final clock = _clock ??= await _restoreClock();
        // Read within the transaction, which excludes all other writers. So a
        // failed one leaves no gap (S-40).
        var number = await _lastNumber();
        await _database.batch((batch) {
          for (final (index, change) in recorded.indexed) {
            final ts = clock.next().toString();
            batch.insert(
              _database.changes,
              ChangesCompanion.insert(
                deviceId: deviceId,
                nr: ++number,
                ts: ts,
                type: change.type,
                objectId: change.objectId,
                fields: change.fields,
              ),
            );
            batch.insertAllOnConflictUpdate(_database.fieldClocks, [
              for (final field in names[index])
                FieldClocksCompanion.insert(
                  type: change.type,
                  objectId: change.objectId,
                  field: field,
                  ts: ts,
                ),
            ]);
          }
        });
        return result;
      });

  /// Changes of [device], oldest first.
  Future<List<Change>> changesOf(String device) async {
    final table = _database.changes;
    final rows =
        await (_database.select(table)
              ..where((c) => c.deviceId.equals(device))
              ..orderBy([(c) => OrderingTerm.asc(c.nr)]))
            .get();
    return [
      for (final row in rows)
        Change(
          deviceId: row.deviceId,
          number: row.nr,
          timestamp: _parse(row.ts),
          type: row.type,
          objectId: row.objectId,
          fields: jsonDecode(row.fields) as Map<String, Object?>,
        ),
    ];
  }

  Future<int> _lastNumber() async {
    final last = _database.changes.nr.max();
    final query = _database.selectOnly(_database.changes)
      ..addColumns([last])
      ..where(_database.changes.deviceId.equals(deviceId));
    return (await query.getSingle()).read(last) ?? 0;
  }

  /// Continues after the highest timestamp of any device (S-41).
  Future<HybridClock> _restoreClock() async {
    final last = _database.changes.ts.max();
    final query = _database.selectOnly(_database.changes)..addColumns([last]);
    final ts = (await query.getSingle()).read(last);
    return HybridClock(
      deviceId: deviceId,
      now: () => _now().millisecondsSinceEpoch,
      last: ts == null ? null : _parse(ts),
    );
  }

  static Timestamp _parse(String ts) =>
      Timestamp.tryParse(ts) ??
      (throw StateError('Malformed timestamp in the change log'));
}
