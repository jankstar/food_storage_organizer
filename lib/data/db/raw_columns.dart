import 'package:drift/drift.dart';

/// Values by column name, as they are in the change log.
Insertable<T> rawColumns<T>(Map<String, Object?> values) =>
    RawValuesInsertable({
      for (final MapEntry(:key, :value) in values.entries)
        key: value == null ? const Constant(null) : Variable(value),
    });
