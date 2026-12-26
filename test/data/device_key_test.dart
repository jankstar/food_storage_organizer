import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/keys/device_key_loader.dart';
import 'package:food_storage_organizer/data/keys/device_key_store.dart';
import 'package:food_storage_organizer/data/keys/keychain_key_store.dart';
import 'package:food_storage_organizer/data/repositories/settings_repository.dart';

import '../support/databases.dart';
import '../support/fakes.dart';
import '../support/memory_key_store.dart';

void main() {
  group('A-23', () {
    late AppDatabase database;
    late SettingsRepository settings;
    late MemoryKeyStore keys;
    late DeviceKeyLoader loader;
    setUp(() {
      database = memoryDatabase();
      addTearDown(database.close);
      settings = SettingsRepository(database);
      keys = MemoryKeyStore();
      loader = DeviceKeyLoader(
        settings,
        keys,
        timeout: const Duration(milliseconds: 50),
      );
    });

    Future<String> deviceId() async => (await settings.load()).deviceId;

    Future<void> addHousehold() => database
        .into(database.households)
        .insert(
          HouseholdsCompanion.insert(
            id: 'h',
            founderId: ownId,
            founderKey: '',
            chain: '[]',
          ),
        );

    test('first start: creates a key, keeps the id', () async {
      final id = await deviceId();
      final keyPair = (await loader.load())!;
      expect(await deviceId(), id);
      expect(keys.keys.keys, [id]);
      expect(keys.keys[id], await keyPair.extractPrivateKeyBytes());
      expect(
        await settings.deviceKey(),
        base64Encode((await keyPair.extractPublicKey()).bytes),
      );
      // The next start finds the same.
      final again = (await loader.load())!;
      expect(await again.extractPublicKey(), await keyPair.extractPublicKey());
      final signature = await Ed25519().sign([1, 2], keyPair: again);
      expect(await Ed25519().verify([1, 2], signature: signature), isTrue);
    });

    test('missing key: new id and key, no household', () async {
      await loader.load();
      final id = await deviceId();
      await addHousehold();
      await settings.setLoadImages(false);
      keys.keys.clear();
      expect(await loader.load(), isNotNull);
      final newId = await deviceId();
      expect(newId, isNot(id));
      expect(keys.keys.keys, [newId]);
      expect(await database.select(database.households).get(), isEmpty);
      expect(await settings.formerHousehold(), 'h');
      expect(await settings.watchLoadImages().first, isFalse);

      // It happens again before the device is admitted.
      keys.keys.clear();
      await loader.load();
      expect(await deviceId(), isNot(newId));
      expect(await settings.formerHousehold(), 'h');
    });

    test('while the app runs, the id does not change', () async {
      await loader.load();
      final id = await deviceId();
      keys.keys.clear();
      expect(await loader.load(mayChangeDevice: false), isNull);
      expect(await deviceId(), id);
      expect(keys.keys, isEmpty);
    });

    test('an error is never a missing key', () async {
      await loader.load();
      await addHousehold();
      final stored = Map.of(keys.keys);
      Future<List<Object>> state() async => [
        await database.select(database.settings).get(),
        await database.select(database.households).get(),
      ];
      final before = await state();
      final breakIt = <String, void Function()>{
        'read': () => keys.canRead = false,
        'silent': () => keys.isSilent = true,
        'length': () => keys.keys.updateAll((_, _) => [1, 2, 3]),
        'other key': () => keys.keys.updateAll((_, _) => List.filled(32, 7)),
      };
      for (final MapEntry(key: what, value: action) in breakIt.entries) {
        action();
        expect(await loader.load(), isNull, reason: what);
        expect(await state(), before, reason: what);
        expect(keys.keys, hasLength(1), reason: what);
        keys
          ..canRead = true
          ..isSilent = false
          ..keys.addAll(stored);
        expect(await loader.load(), isNotNull, reason: what);
      }
    });

    test('an error on the first start creates nothing', () async {
      final id = await deviceId();
      keys.canRead = false;
      expect(await loader.load(), isNull);
      expect(keys.keys, isEmpty);
      expect(await settings.deviceKey(), isNull);
      keys
        ..canRead = true
        ..canWrite = false;
      expect(await loader.load(), isNull);
      expect(await settings.deviceKey(), isNull);
      keys
        ..canWrite = true
        ..isSilentOnCreate = true;
      expect(await loader.load(), isNull);
      expect(await settings.deviceKey(), isNull);
      keys.isSilentOnCreate = false;
      expect(await loader.load(), isNotNull);
      expect(await deviceId(), id);
    });

    test('a failure while replacing the id changes nothing', () async {
      await loader.load();
      final id = await deviceId();
      await addHousehold();
      keys.keys.clear();
      keys.canWrite = false;
      expect(await loader.load(), isNull);
      expect(await deviceId(), id);
      expect(await database.select(database.households).get(), hasLength(1));
    });

    test('ended right after creating the key: it is used', () async {
      final keyPair = await Ed25519().newKeyPair();
      keys.keys[await deviceId()] = await keyPair.extractPrivateKeyBytes();
      final loaded = (await loader.load())!;
      expect(await loaded.extractPublicKey(), await keyPair.extractPublicKey());
      expect(await settings.deviceKey(), isNotNull);
    });
  });

  group('keychain', () {
    const channel = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    const store = KeychainKeyStore();
    final key = List.generate(32, (i) => i);
    late Map<String, String> content;
    late List<MethodCall> calls;

    /// Fails with this status in the given method.
    late Map<String, int> errors;
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      content = {};
      calls = [];
      errors = {};
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            ..setMockMethodCallHandler(channel, (call) async {
              calls.add(call);
              if (errors[call.method] case final status?) {
                throw PlatformException(
                  code: 'Unexpected security result code',
                  message: 'secret text',
                  details: status,
                );
              }
              final arguments = call.arguments as Map;
              final name = arguments['key'] as String;
              switch (call.method) {
                case 'read':
                  return content[name];
                case 'containsKey':
                  return content.containsKey(name);
                case 'write':
                  content[name] = arguments['value'] as String;
              }
              return null;
            });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      });
    });

    test('options of iPhone and Mac (A-21, A-24)', () async {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
        debugDefaultTargetPlatformOverride = platform;
        content.clear();
        calls.clear();
        expect(await store.read(ownId), isNull);
        await store.create(ownId, key);
        expect(await store.read(ownId), key);
        for (final call in calls) {
          final options = (call.arguments as Map)['options'] as Map;
          expect(options['synchronizable'], 'false');
          if (platform == TargetPlatform.iOS) {
            expect(options['accessibility'], 'first_unlock_this_device');
          } else {
            expect(options['usesDataProtectionKeychain'], 'false');
            expect(options['accessibility'], isNull);
          }
        }
        expect(calls.map((c) => c.method), isNot(contains('delete')));
      }
    });

    test('errors keep their status, but not their text', () async {
      for (final method in ['read', 'containsKey', 'write']) {
        errors = {method: -25308};
        await expectLater(
          method == 'write' ? store.create(ownId, key) : store.read(ownId),
          throwsA(
            isA<DeviceKeyException>().having((e) => e.code, 'code', '-25308'),
          ),
        );
      }
      expect(content, isEmpty);
    });

    test('unreadable content is not a missing key', () async {
      content[ownId] = '%';
      await expectLater(store.read(ownId), throwsA(isA<DeviceKeyException>()));
    });

    test('an existing key is never replaced', () async {
      await store.create(ownId, key);
      await expectLater(
        store.create(ownId, List.filled(32, 9)),
        throwsA(isA<DeviceKeyException>()),
      );
      expect(await store.read(ownId), key);
    });
  });
}
