import 'dart:async';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:flutter/widgets.dart';

import '../data/db/app_database.dart';
import '../data/db/change_log.dart';
import '../data/images/product_images.dart';
import '../data/repositories/product_repository.dart';
import '../data/repositories/product_usage.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/shopping_repository.dart';
import '../data/repositories/storage_location_repository.dart';
import '../network/discovery/discovery_controller.dart';
import 'app.dart';
import 'app_services.dart';
import 'database_error_app.dart';

/// Opens the database, then creates the app with the stored settings. If the
/// database cannot be opened, the result is an error page (A-13).
Future<Widget> createApp({
  required QueryExecutor executor,
  required Future<DiscoveryController> Function(LocalSettings settings)
  createController,
  required AppServices services,
}) async {
  final database = AppDatabase(executor);
  final repository = SettingsRepository(database);
  final LocalSettings settings;
  try {
    settings = await repository.load();
  } catch (error) {
    return DatabaseErrorApp(error: database.schemaError ?? error);
  }
  final log = ChangeLog(database, deviceId: settings.deviceId);
  final products = ProductRepository(
    database,
    log,
    usage: ShoppingProductUsage(database),
  );
  if (services.images case final StoredProductImages images) {
    unawaited(images.cleanUp(products.imageUrls));
  }
  return FoodStorageApp(
    controller: await createController(settings),
    settings: repository,
    language: settings.language,
    shopping: ShoppingRepository(database, log, products),
    products: products,
    locations: StorageLocationRepository(database),
    services: services,
  );
}
