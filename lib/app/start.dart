import 'dart:async';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show QueryExecutor;
import 'package:flutter/widgets.dart';

import '../data/db/app_database.dart';
import '../data/db/change_log.dart';
import '../data/db/database_backup.dart';
import '../data/images/product_images.dart';
import '../data/keys/device_key_loader.dart';
import '../data/keys/device_key_store.dart';
import '../data/repositories/household.dart';
import '../data/repositories/household_repository.dart';
import '../data/repositories/product_repository.dart';
import '../data/repositories/product_usage.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/shopping_repository.dart';
import '../data/repositories/storage_location_repository.dart';
import '../network/discovery/peer.dart';
import 'app.dart';
import 'app_services.dart';
import 'database_error_app.dart';
import 'household_controller.dart';

/// Opens the database, then creates the app with the stored settings. If the
/// database cannot be opened, the result is an error page (A-13).
Future<Widget> createApp({
  required QueryExecutor executor,
  required DeviceKeyStore keys,
  required HouseholdNetwork network,
  required PeerPlatform platform,
  required AppServices services,
}) async {
  final database = AppDatabase(executor);
  final repository = SettingsRepository(database);
  final keyLoader = DeviceKeyLoader(repository, keys);
  final SimpleKeyPair? keyPair;
  final LocalSettings settings;
  final ChangeLog log;
  final HouseholdRepository households;
  final StoredHousehold? household;
  try {
    // May give this device a new id, so it comes before everything that uses
    // the id (A-23).
    keyPair = await keyLoader.load();
    settings = await repository.load();
    log = ChangeLog(database, deviceId: settings.deviceId);
    households = HouseholdRepository(database, log, repository);
    household = await households.load();
  } catch (error) {
    return DatabaseErrorApp(error: database.schemaError ?? error);
  }
  final products = ProductRepository(
    database,
    log,
    usage: ShoppingProductUsage(database),
  );
  if (services.images case final StoredProductImages images) {
    unawaited(images.cleanUp(products.imageUrls));
  }
  return FoodStorageApp(
    household: HouseholdController(
      deviceId: settings.deviceId,
      platform: platform,
      repository: households,
      backup: DatabaseBackup(database),
      network: network,
      loadKey: () => keyLoader.load(mayChangeDevice: false),
      connectMode: settings.connectMode,
    )..open(keyPair, household),
    settings: repository,
    language: settings.language,
    shopping: ShoppingRepository(database, log, products),
    products: products,
    locations: StorageLocationRepository(database),
    services: services,
  );
}
