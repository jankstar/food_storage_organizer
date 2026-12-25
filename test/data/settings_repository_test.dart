import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/repositories/settings_repository.dart';
import 'package:food_storage_organizer/network/discovery/device_id.dart';
import 'package:food_storage_organizer/network/signaling/connect_policy.dart';

import '../support/databases.dart';

void main() {
  late AppDatabase database;
  late SettingsRepository settings;

  setUp(() {
    database = memoryDatabase();
    settings = SettingsRepository(database);
  });
  tearDown(() => database.close());

  Future<void> store(String key, String value) => database
      .into(database.settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  test('creates the device id once', () async {
    final first = await settings.load();
    expect(isDeviceId(first.deviceId), isTrue);
    expect(first.connectMode, ConnectMode.automatic);
    final second = await SettingsRepository(database).load();
    expect(second.deviceId, first.deviceId);
  });

  test('keeps the mode', () async {
    for (final mode in [ConnectMode.button, ConnectMode.automatic]) {
      await settings.setConnectMode(mode);
      expect((await SettingsRepository(database).load()).connectMode, mode);
    }
  });

  test('reports the mode and its changes', () async {
    final modes = <ConnectMode>[];
    final subscription = settings.watchConnectMode().listen(modes.add);
    await pumpEventQueue();
    await settings.setConnectMode(ConnectMode.button);
    await pumpEventQueue();
    await settings.setConnectMode(ConnectMode.button);
    await store('other', 'x');
    await pumpEventQueue();
    expect(modes, [ConnectMode.automatic, ConnectMode.button]);
    await subscription.cancel();
  });

  test('invalid values are replaced or ignored', () async {
    for (final value in ['', 'x', '3F2A0000-0000-4000-8000-000000000002']) {
      await store('device_id', value);
      await store('connect_mode', value);
      final loaded = await settings.load();
      expect(isDeviceId(loaded.deviceId), isTrue);
      expect(loaded.connectMode, ConnectMode.automatic);
      expect((await settings.load()).deviceId, loaded.deviceId);
      expect(await settings.watchConnectMode().first, ConnectMode.automatic);
    }
  });
}
