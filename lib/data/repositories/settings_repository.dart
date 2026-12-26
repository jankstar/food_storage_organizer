import '../../core/app_language.dart';
import '../../core/shopping_sort.dart';
import '../../network/discovery/device_id.dart';
import '../../network/signaling/connect_policy.dart';
import '../db/app_database.dart';

/// Settings needed to start the app.
class LocalSettings {
  const LocalSettings({
    required this.deviceId,
    required this.connectMode,
    required this.language,
  });

  final String deviceId;
  final ConnectMode connectMode;
  final AppLanguage language;
}

/// Reads and writes the settings of this device.
class SettingsRepository {
  SettingsRepository(this._database);

  static const _deviceIdKey = 'device_id';
  static const _connectModeKey = 'connect_mode';
  static const _languageKey = 'language';
  static const _shoppingSortKey = 'shopping_sort';
  static const _loadImagesKey = 'load_images';
  static const _deviceKeyKey = 'device_key';
  static const _formerHouseholdKey = 'former_household';

  final AppDatabase _database;

  /// Reads all settings. Creates the device id on the first start.
  Future<LocalSettings> load() => _database.transaction(() async {
    var deviceId = await _read(_deviceIdKey);
    if (deviceId == null || !isDeviceId(deviceId)) {
      deviceId = generateDeviceId();
      await _write(_deviceIdKey, deviceId);
    }
    return LocalSettings(
      deviceId: deviceId,
      connectMode: _parseMode(await _read(_connectModeKey)),
      language: AppLanguage.parse(await _read(_languageKey)),
    );
  });

  /// Public key of this device in base64, or null if no key pair was created
  /// yet. The private one is in the keychain only (A-21).
  Future<String?> deviceKey() => _read(_deviceKeyKey);

  Future<void> setDeviceKey(String publicKey) =>
      _write(_deviceKeyKey, publicKey);

  /// The database comes from another device: this one gets an id and key of its
  /// own and leaves the household, whose id is remembered. Everything else
  /// stays (A-23).
  Future<void> becomeNewDevice(String deviceId, String publicKey) =>
      _database.transaction(() async {
        final household = await _database
            .select(_database.households)
            .getSingleOrNull();
        if (household != null) {
          await _write(_formerHouseholdKey, household.id);
          await _database.delete(_database.households).go();
        }
        await _write(_deviceIdKey, deviceId);
        await setDeviceKey(publicKey);
      });

  /// The household this device belonged to until it got a new id.
  Future<String?> formerHousehold() => _read(_formerHouseholdKey);

  Future<void> clearFormerHousehold() => (_database.delete(
    _database.settings,
  )..where((s) => s.key.equals(_formerHouseholdKey))).go();

  /// The current mode, then every change (B-76).
  Stream<ConnectMode> watchConnectMode() =>
      _watch(_connectModeKey).map(_parseMode).distinct();

  Future<void> setConnectMode(ConnectMode mode) =>
      _write(_connectModeKey, mode.name);

  /// The current language, then every change (B-07).
  Stream<AppLanguage> watchLanguage() =>
      _watch(_languageKey).map(AppLanguage.parse).distinct();

  Future<void> setLanguage(AppLanguage language) =>
      _write(_languageKey, language.code);

  /// The current order of the shopping list, then every change (B-11).
  Stream<ShoppingSort> watchShoppingSort() =>
      _watch(_shoppingSortKey).map(ShoppingSort.parse).distinct();

  Future<void> setShoppingSort(ShoppingSort sort) =>
      _write(_shoppingSortKey, sort.name);

  /// Whether pictures may be loaded from the internet, then every change
  /// (B-31). On unless switched off.
  Stream<bool> watchLoadImages() =>
      _watch(_loadImagesKey).map((value) => value != 'false').distinct();

  Future<void> setLoadImages(bool value) => _write(_loadImagesKey, '$value');

  /// Falls back to the default if the value is missing or unknown.
  static ConnectMode _parseMode(String? value) =>
      ConnectMode.values.asNameMap()[value] ?? ConnectMode.automatic;

  Future<String?> _read(String key) async => (await (_database.select(
    _database.settings,
  )..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Stream<String?> _watch(String key) => (_database.select(
    _database.settings,
  )..where((s) => s.key.equals(key))).watchSingleOrNull().map((r) => r?.value);

  Future<void> _write(String key, String value) => _database
      .into(_database.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
