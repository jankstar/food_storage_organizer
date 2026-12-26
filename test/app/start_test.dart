import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app.dart';
import 'package:food_storage_organizer/app/app_version.dart';
import 'package:food_storage_organizer/app/database_error_app.dart';
import 'package:food_storage_organizer/app/household_controller.dart';
import 'package:food_storage_organizer/app/start.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/signaling/connect_policy.dart';

import '../support/fakes.dart';
import '../support/languages.dart';
import '../support/memory_key_store.dart';

void main() {
  late Directory directory;
  late File file;
  setUp(() {
    directory = Directory.systemTemp.createTempSync('fso_test');
    file = File('${directory.path}/test.sqlite');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  test('the version is the one in pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((line) => line.startsWith('version:'));
    expect(line.substring(8).trim().split('+').first, appVersion);
  });

  test('every start gets the stored device id and mode', () async {
    final starts = <HouseholdController>[];
    final keys = MemoryKeyStore();
    final modes = <ConnectMode>[];
    for (var i = 0; i < 2; i++) {
      final executor = NativeDatabase(file);
      final app = await createApp(
        executor: executor,
        keys: keys,
        network: unusedNetwork(),
        platform: PeerPlatform.macos,
        services: Harness().services,
      );
      app as FoodStorageApp;
      starts.add(app.household);
      expect(app.household.hasKey, isTrue);
      modes.add((await app.settings.load()).connectMode);
      await app.settings.setConnectMode(ConnectMode.button);
      app.household.dispose();
      await executor.close();
    }
    expect(starts.first.deviceId, starts.last.deviceId);
    expect(modes, [ConnectMode.automatic, ConnectMode.button]);
  });

  test('a damaged file leads to the error page and is not touched', () async {
    file.writeAsStringSync('This is not a database. ' * 100);
    final before = file.readAsBytesSync();
    final app = await createApp(
      executor: NativeDatabase(file),
      keys: MemoryKeyStore(),
      network: unusedNetwork(),
      platform: PeerPlatform.macos,
      services: Harness().services,
    );
    expect(app, isA<DatabaseErrorApp>());
    expect(file.readAsBytesSync(), before);
    expect(directory.listSync(), hasLength(1));
  });

  test('errors also arrive from the background isolate of the app', () async {
    // The way drift_flutter opens the file.
    Future<Widget> start() => createApp(
      executor: NativeDatabase.createInBackground(file),
      keys: MemoryKeyStore(),
      network: unusedNetwork(),
      platform: PeerPlatform.macos,
      services: Harness().services,
    );
    final newer = AppDatabase(NativeDatabase(file));
    await newer.customStatement('PRAGMA user_version = 99');
    await newer.close();
    var before = file.readAsBytesSync();
    final app = await start();
    expect(
      (app as DatabaseErrorApp).error,
      isA<UnsupportedSchemaException>()
          .having((e) => e.found, 'found', 99)
          .having((e) => e.supported, 'supported', 5),
    );
    expect(file.readAsBytesSync(), before);

    file.writeAsStringSync('This is not a database. ' * 100);
    before = file.readAsBytesSync();
    expect(await start(), isA<DatabaseErrorApp>());
    expect(file.readAsBytesSync(), before);
  });

  testWidgets('the error page', (tester) async {
    useLanguages(tester, ['de']);
    await tester.pumpWidget(const DatabaseErrorApp(error: 'code 26'));
    expect(find.text('Die Datenbank lässt sich nicht öffnen.'), findsOneWidget);
    expect(find.text('code 26'), findsOneWidget);
    expect(find.text('Einkauf'), findsNothing);
  });
}
