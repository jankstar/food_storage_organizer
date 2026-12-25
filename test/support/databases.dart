import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';

/// Leaves no timers behind when a query stream ends, as widget tests demand.
QueryExecutor memoryExecutor() => DatabaseConnection(
  NativeDatabase.memory(),
  closeStreamsSynchronously: true,
);

AppDatabase memoryDatabase() => AppDatabase(memoryExecutor());
