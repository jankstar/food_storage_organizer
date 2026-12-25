import 'package:drift/drift.dart' show QueryExecutor;
import 'package:flutter/widgets.dart';

import '../data/db/app_database.dart';
import '../data/repositories/settings_repository.dart';
import '../network/discovery/discovery_controller.dart';
import 'app.dart';
import 'database_error_app.dart';

/// Opens the database, then creates the app with the stored settings. If the
/// database cannot be opened, the result is an error page (A-13).
Future<Widget> createApp({
  required QueryExecutor executor,
  required Future<DiscoveryController> Function(LocalSettings settings)
  createController,
}) async {
  final database = AppDatabase(executor);
  final repository = SettingsRepository(database);
  final LocalSettings settings;
  try {
    settings = await repository.load();
  } catch (error) {
    return DatabaseErrorApp(error: database.schemaError ?? error);
  }
  return FoodStorageApp(
    controller: await createController(settings),
    settings: repository,
  );
}
