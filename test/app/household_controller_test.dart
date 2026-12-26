import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/household_controller.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/pairing/invitation.dart';
import 'package:food_storage_organizer/network/pairing/pairing_inviter.dart';
import 'package:food_storage_organizer/network/pairing/pairing_joiner.dart';
import 'package:food_storage_organizer/network/signaling/connect_policy.dart';
import 'package:food_storage_organizer/network/signaling/peer_connector.dart';

import '../support/lan.dart';
import '../support/memory_key_store.dart';

Matcher _failed(JoinFailure failure) =>
    isA<JoinFailed>().having((s) => s.failure, 'failure', failure);

/// Complete apps with real files, keys and messages, in a network in memory.
void main() {
  late Lan lan;
  setUp(() => lan = Lan());

  Future<void> addData(LanDevice device) async {
    await device.app.products.create(
      const ProductDraft(name: 'Reis', eans: {'4006381333931'}),
    );
    await device.app.shopping.addText('Milch');
  }

  Future<List<String?>> memberNames(LanDevice device) async => [
    for (final member in (await device.overview).members) member.name,
  ];

  test('nothing happens in the network without a household (S-49)', () async {
    final device = await lan.add();
    expect(device.household.hasKey, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(lan.announcing, isEmpty);
    expect(lan.searching, isEmpty);
  });

  test('creating keeps all data and connects at once (S-08)', () async {
    final device = await lan.add();
    await addData(device);
    final before = await device.dump();
    await device.create('Anna', 'Mein iPhone');
    await until(() => lan.announcing.contains(device));

    final overview = await device.overview;
    expect(overview.hasHousehold, isTrue);
    final member = overview.members.single;
    expect(member.name, 'Anna');
    expect(member.devices.single.name, 'Mein iPhone');
    expect(member.devices.single.isOwn, isTrue);
    final after = await device.dump();
    for (final table in ['product', 'product_ean', 'shopping_item']) {
      expect(after[table], before[table]);
      expect(after[table], isNotEmpty);
    }
    // Member and device are in the log, the rest is local.
    final log = await device.select('SELECT * FROM change ORDER BY nr');
    expect(log.skip((before['change']! as List).length).map((c) => c['type']), [
      'member',
      'device',
    ]);
    final household = (after['household']! as List).single as Map;
    expect(jsonEncode(log), isNot(contains(household['id'])));
    expect(log.map((c) => c['type']), isNot(contains('household')));
  });

  test('three devices; the first accepts the third by its chain', () async {
    final first = await lan.add();
    final second = await lan.add(platform: PeerPlatform.macos);
    final third = await lan.add();
    await first.create();
    await pair(first, second, name: 'Mac');
    await until(() => first.linkTo(second) is LinkTrusted);
    await until(() => second.linkTo(first) is LinkTrusted);

    await pair(second, third, owner: const NewMember('Ben'), name: 'iPhone');
    await until(() => first.linkTo(third) is LinkTrusted);
    await until(() => third.linkTo(first) is LinkTrusted);
    await until(() => third.linkTo(second) is LinkTrusted);

    for (final device in [second, third]) {
      final overview = await device.overview;
      expect(overview.members.map((m) => m.name), [
        'Anna',
        'Ben',
      ], reason: device.id);
      expect(overview.members.first.devices, hasLength(2));
      expect(overview.members.last.devices.single.name, 'iPhone');
      expect(overview.members.map((m) => m.color).toSet(), hasLength(2));
    }
    // The first one was not there, so it knows only the certificate (S-06).
    await until(() => first.linkTo(third) is LinkTrusted);
    var unassigned = (await first.overview).unassigned;
    for (var i = 0; i < 100 && unassigned.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      unassigned = (await first.overview).unassigned;
    }
    expect(unassigned.single.id, third.id);
    expect(unassigned.single.name, isNull);
    expect(unassigned.single.platform, isNull);
    final log = jsonEncode(await first.select('SELECT * FROM change'));
    expect(log, isNot(contains(third.id)));
    expect(log, contains(second.id));
  });

  test(
    'what comes with the admission has no log and no clocks (S-05)',
    () async {
      final host = await lan.add();
      final guest = await lan.add();
      await host.create();
      await pair(host, guest);
      expect(await guest.select('SELECT * FROM device'), hasLength(2));
      expect(await guest.select('SELECT * FROM change'), isEmpty);
      expect(await guest.select('SELECT * FROM field_clock'), isEmpty);
      expect(
        await host.select("SELECT * FROM field_clock WHERE type = 'device'"),
        isNotEmpty,
      );
    },
  );

  test('neither key nor secret reach database or event log', () async {
    final host = await lan.add();
    final guest = await lan.add();
    await host.create();
    final invitation = await host.invite();
    await guest.join(invitation);
    await until(() => host.inviter.request != null);
    await host.inviter.accept(const NewMember('Ben'));
    await guest.joined();
    await until(() => host.linkTo(guest) is LinkTrusted);
    for (final device in [host, guest]) {
      final everything =
          jsonEncode(await device.dump()) + device.household.discovery!.logText;
      for (final secret in [
        ...host.keys.keys.values,
        ...guest.keys.keys.values,
        invitation.secret,
      ]) {
        expect(everything, isNot(contains(base64Encode(secret))));
        expect(
          everything,
          isNot(contains(base64UrlEncode(secret).replaceAll('=', ''))),
        );
      }
      expect(device.household.discovery!.logText, isNot(contains('FSO1')));
    }
  });

  test('after a restart the household is still there', () async {
    final host = await lan.add();
    final guest = await lan.add();
    await host.create();
    await pair(host, guest);
    final id = guest.id;
    for (final device in [host, guest]) {
      await device.stop();
      await device.start();
    }
    expect(guest.id, id);
    expect(guest.household.discovery, isNotNull);
    await until(() => host.linkTo(guest) is LinkTrusted);
    await until(() => guest.linkTo(host) is LinkTrusted);
    expect(await memberNames(guest), ['Anna']);
    // The invitation ended with the app.
    expect(host.inviter.invitation, isNull);
    expect(host.inviter.hasInvitations, isFalse);
  });

  test('the connection mode applies to the new connection', () async {
    final device = await lan.add();
    device.household.connectMode = ConnectMode.button;
    await device.create();
    expect(device.household.discovery!.connectMode, ConnectMode.button);
  });

  group('own data', () {
    late LanDevice host;
    late LanDevice guest;
    setUp(() async {
      host = await lan.add();
      guest = await lan.add();
      await host.create();
      await addData(guest);
      await guest.app.settings.setConnectMode(ConnectMode.button);
      expect(await guest.household.repository.ownData(), (
        products: 1,
        entries: 1,
      ));
    });

    test('are kept', () async {
      final before = await guest.dump();
      await pair(host, guest);
      final after = await guest.dump();
      for (final table in [
        'product',
        'product_ean',
        'shopping_item',
        'change',
        'field_clock',
        'storage_location',
      ]) {
        expect(after[table], before[table], reason: table);
      }
    });

    test('are deleted when starting empty, settings stay', () async {
      final before = await guest.dump();
      await guest.select(
        "UPDATE storage_location SET name = 'x', deleted = 1 RETURNING id",
      );
      await pair(host, guest, startEmpty: true);
      final after = await guest.dump();
      for (final table in [
        'product',
        'product_ean',
        'shopping_item',
        'change',
        'field_clock',
      ]) {
        expect(after[table], isEmpty, reason: table);
      }
      expect(after['storage_location'], before['storage_location']);
      expect(after['setting'], before['setting']);
      // The copy still has everything.
      final copy = await lan.add(
        copyOf: guest.backups.single,
        keys: guest.keys,
      );
      expect((await copy.dump())['product'], before['product']);
      expect((await copy.dump())['change'], before['change']);
    });

    test('are deleted only with the admission', () async {
      final before = await guest.dump();
      await guest.join(await host.invite(), startEmpty: true);
      await until(() => host.inviter.request != null);
      expect(await guest.dump(), before);
      await host.inviter.decline();
      expect(await guest.joined(), _failed(JoinFailure.declined));
      expect(await guest.dump(), before);
      expect(guest.backups, isEmpty);
    });

    test('are safe if no copy can be made before asking (A-15)', () async {
      final before = await guest.dump();
      await guest.setWritable(false);
      await guest.join(await host.invite(), startEmpty: true);
      expect(await guest.joined(), _failed(JoinFailure.backup));
      expect(await guest.dump(), before);
      expect(host.inviter.request, isNull);
      expect(lan.searching, isNot(contains(guest)));
    });

    test('are safe if no copy can be made before saving', () async {
      final before = await guest.dump();
      await guest.join(await host.invite(), startEmpty: true);
      await until(() => host.inviter.request != null);
      await guest.setWritable(false);
      await host.inviter.accept(const NewMember('Ben'));
      expect(await guest.joined(), _failed(JoinFailure.backup));
      expect(await guest.dump(), before);
      expect(guest.household.discovery, isNull);
    });

    test('are safe if saving fails', () async {
      await guest.select(
        'CREATE TRIGGER broken BEFORE INSERT ON household '
        "BEGIN SELECT RAISE(ABORT, 'broken'); END",
      );
      final before = await guest.dump();
      await guest.join(await host.invite(), startEmpty: true);
      await until(() => host.inviter.request != null);
      await host.inviter.accept(const NewMember('Ben'));
      expect(await guest.joined(), _failed(JoinFailure.notSaved));
      expect(await guest.dump(), before);
      expect(guest.backups, isEmpty);
    });
  });

  group('cancelled', () {
    late LanDevice host;
    late LanDevice guest;
    late Map<String, Object?> before;
    setUp(() async {
      host = await lan.add();
      guest = await lan.add();
      await host.create();
      await addData(guest);
      before = await guest.dump();
    });

    Future<void> expectUnchanged() async {
      await until(() => !lan.searching.contains(guest));
      expect(guest.household.discovery, isNull);
      expect(guest.household.joinState, isNull);
      expect(await guest.dump(), before);
      expect(guest.backups, isEmpty);
      expect(lan.announcing, isNot(contains(guest)));
    }

    test('at once', () async {
      final joining = guest.join(await host.invite());
      await guest.household.cancelJoin();
      await joining;
      await expectUnchanged();
    });

    test('while searching', () async {
      final invitation = await host.invite();
      await host.stop();
      await guest.join(invitation);
      await until(() => lan.searching.contains(guest));
      expect(guest.household.joinState, isA<JoinSearching>());
      await guest.household.cancelJoin();
      await expectUnchanged();
    });

    test('while waiting for the decision', () async {
      await guest.join(await host.invite());
      await until(() => guest.household.joinState is JoinAsking);
      await guest.household.cancelJoin();
      await expectUnchanged();
      // An answer that comes too late changes nothing.
      await until(() => host.inviter.request != null);
      await host.inviter.accept(const NewMember('Ben'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await expectUnchanged();
    });

    test('by closing the app', () async {
      await guest.join(await host.invite());
      await until(() => guest.household.joinState is JoinAsking);
      await guest.stop();
      await guest.start();
      expect(guest.household.discovery, isNull);
      expect(await guest.dump(), before);
    });

    test('then a new attempt works', () async {
      final invitation = await host.invite();
      await guest.join(invitation);
      await until(() => guest.household.joinState is JoinAsking);
      await guest.household.cancelJoin();
      await guest.join(invitation);
      await until(() => host.inviter.request != null);
      await until(() => guest.household.joinState is JoinAsking);
      // The second request replaces the first one.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await host.inviter.accept(const NewMember('Ben'));
      expect(await guest.joined(), isNull);
      expect(guest.household.discovery, isNotNull);
    });
  });

  test('admitted again after cancelling: one entry, new member', () async {
    final host = await lan.add();
    final guest = await lan.add();
    await host.create();
    await guest.join(await host.invite(), name: 'Alt');
    await until(() => host.inviter.request != null);
    // Cancelled while the other user confirms.
    await guest.household.cancelJoin();
    await host.inviter.accept(const NewMember('Ben'));
    expect((await guest.overview).hasHousehold, isFalse);
    var members = (await host.overview).members;
    expect(members.map((m) => m.name), ['Anna', 'Ben']);
    expect(members.last.devices.single.id, guest.id);

    await pair(host, guest, name: 'Neu');
    for (final device in [host, guest]) {
      final overview = await device.overview;
      members = overview.members;
      expect(members.map((m) => m.name), ['Anna', 'Ben']);
      expect(members.first.devices.map((d) => d.id), [host.id, guest.id]);
      expect(members.first.devices.last.name, 'Neu');
      expect(members.last.devices, isEmpty);
      expect(overview.unassigned, isEmpty);
      expect(await device.select('SELECT id FROM device'), hasLength(2));
    }
    await until(() => host.linkTo(guest) is LinkTrusted);
    // The synchronization will bring the new member to the others, too.
    final change = (await host.select(
      "SELECT fields FROM change WHERE object_id = '${guest.id}' "
      'ORDER BY nr DESC LIMIT 1',
    )).single;
    expect(
      (jsonDecode(change['fields']! as String) as Map)['member_id'],
      members.first.id,
    );
  });

  test('a lost answer is repeated (S-05)', () async {
    final host = await lan.add();
    final guest = await lan.add();
    await host.create();
    var lost = 0;
    lan.isLost = (_, bytes) => isMessage(bytes, 'pair_accept') && lost++ == 0;
    await pair(host, guest, owner: const NewMember('Ben'));
    expect(lost, 2);
    // Admitted only once.
    expect(await memberNames(host), ['Anna', 'Ben']);
    expect(await memberNames(guest), ['Anna', 'Ben']);
  });

  test('used, wrong and ended invitations are told apart', () async {
    final host = await lan.add();
    final guest = await lan.add();
    final late = await lan.add();
    await host.create();
    final invitation = await host.invite();
    await guest.join(invitation);
    await until(() => host.inviter.request != null);
    await late.join(invitation);
    expect(await late.joined(), _failed(JoinFailure.used));
    await host.inviter.accept(const NewMember('Ben'));
    await guest.joined();

    final next = await host.invite();
    await late.join(
      Invitation.create(
        householdId: next.householdId,
        deviceId: next.deviceId,
        publicKey: next.publicKey,
        expiresAt: next.expiresAt,
      ),
    );
    expect(await late.joined(), _failed(JoinFailure.invalid));

    await host.inviter.end();
    await late.join(next);
    expect(await late.joined(), _failed(JoinFailure.expired));
    expect((await late.overview).hasHousehold, isFalse);
  });

  test('leaving the page tells the waiting device', () async {
    final host = await lan.add();
    final guest = await lan.add();
    await host.create();
    await guest.join(await host.invite());
    await until(() => host.inviter.request != null);
    await host.inviter.end();
    expect(await guest.joined(), _failed(JoinFailure.expired));
    expect(await host.select('SELECT * FROM device'), hasLength(1));
  });

  test('a removed device is rejected (S-07)', () async {
    final host = await lan.add();
    final guest = await lan.add();
    await host.create();
    await pair(host, guest);
    await until(() => host.linkTo(guest) is LinkTrusted);
    await host.stop();
    await host.start();
    await host.select(
      "UPDATE device SET removed = 1 WHERE id = '${guest.id}' RETURNING id",
    );
    await host.stop();
    await host.start();
    await until(
      () =>
          host.linkTo(guest) is LinkRejected ||
          guest.linkTo(host) is LinkRejected,
    );
    expect(host.linkTo(guest), isNot(isA<LinkTrusted>()));
  });

  group('the key', () {
    test('of the first start is kept, like the device id (A-23)', () async {
      final device = await lan.add();
      final id = device.id;
      expect(device.keys.keys.keys, [id]);
      final key = device.keys.keys[id];
      await device.stop();
      await device.start();
      expect(device.id, id);
      expect(device.keys.keys, {id: key});
    });

    test('cannot be read: the app works, the connection is off', () async {
      final device = await lan.add();
      await device.create();
      await addData(device);
      final before = await device.dump();
      final keys = Map.of(device.keys.keys);
      await device.stop();
      device.keys.canRead = false;
      await device.start();
      expect(device.household.hasKey, isFalse);
      expect(device.household.discovery, isNull);
      expect(lan.announcing, isEmpty);
      expect(await device.dump(), before);
      expect(device.keys.keys, keys);
      expect(await memberNames(device), ['Anna']);
      await device.app.shopping.addText('Brot');

      await device.household.retryKey();
      expect(device.household.hasKey, isFalse);
      device.keys.canRead = true;
      await device.household.retryKey();
      expect(device.household.hasKey, isTrue);
      await until(() => lan.announcing.contains(device));
    });

    test('is missing: the device asks to be admitted again', () async {
      final host = await lan.add();
      final old = await lan.add();
      await host.create();
      await addData(old);
      await pair(host, old, name: 'Altes iPhone');
      await old.stop();
      final data = {...await _dumpOf(lan, old)};

      // The database on a new iPhone, without the key.
      final restored = await lan.add(copyOf: old.file, keys: MemoryKeyStore());
      expect(restored.id, isNot(old.id));
      expect(restored.keys.keys.keys, [restored.id]);
      expect(restored.household.discovery, isNull);
      final overview = await restored.overview;
      expect(overview.hasHousehold, isFalse);
      expect(overview.needsReadmission, isTrue);
      final dump = await restored.dump();
      for (final table in [
        'product',
        'shopping_item',
        'change',
        'member',
        'device',
      ]) {
        expect(dump[table], data[table], reason: table);
        expect(dump[table], isNotEmpty, reason: table);
      }

      // The same household: members and devices stay as they are.
      await pair(host, restored, name: 'Neues iPhone');
      final after = await restored.dump();
      expect(after['member'], data['member']);
      expect(after['change'], data['change']);
      expect(after['device'], containsAll(data['device']! as List<Object?>));
      expect(after['device'], hasLength(3));
      expect((await restored.overview).needsReadmission, isFalse);
      expect((await restored.overview).hasHousehold, isTrue);
      final names = [
        for (final device in (await restored.overview).members.single.devices)
          device.name,
      ];
      expect(names, containsAll(['Altes iPhone', 'Neues iPhone']));
    });

    for (final way in ['joining another household', 'creating one']) {
      for (final startEmpty in way.startsWith('j') ? [false, true] : [false]) {
        test('is missing, then $way, empty $startEmpty', () async {
          final host = await lan.add();
          final old = await lan.add();
          await host.create('Früher');
          await pair(host, old);
          await old.stop();
          final restored = await lan.add(
            copyOf: old.file,
            keys: MemoryKeyStore(),
          );
          if (way.startsWith('j')) {
            final other = await lan.add();
            await other.create('Neu');
            await pair(other, restored, startEmpty: startEmpty);
          } else {
            await restored.create('Neu');
          }
          expect(await memberNames(restored), ['Neu']);
          expect((await restored.overview).unassigned, isEmpty);
          expect((await restored.overview).needsReadmission, isFalse);
          final rows = [
            ...await restored.select('SELECT id, deleted FROM member'),
            ...await restored.select('SELECT id, deleted FROM device'),
          ];
          final gone = [
            for (final row in rows)
              if (row['deleted'] == 1) row['id'],
          ];
          // Member, host and old device.
          expect(gone, hasLength(3));
          final logged = [
            for (final change in await restored.select(
              "SELECT object_id FROM change WHERE fields = '{\"deleted\":true}'",
            ))
              change['object_id'],
          ];
          expect(logged, startEmpty ? isEmpty : unorderedEquals(gone));
        });
      }
    }
  });

  test('only the last three copies stay (A-15)', () async {
    final host = await lan.add();
    final guest = await lan.add();
    await host.create();
    for (final day in [1, 2, 3, 4]) {
      File('${guest.file.path}.backup-2026010${day}T000000000Z')
          .writeAsStringSync('$day');
    }
    await pair(host, guest);
    final names = [
      for (final file in guest.backups)
        if (file.lengthSync() == 1) file.readAsStringSync(),
    ];
    expect(guest.backups, hasLength(3));
    expect(names, unorderedEquals(['3', '4']));
  });
}

/// Reads the data of a stopped device.
Future<Map<String, Object?>> _dumpOf(Lan lan, LanDevice device) async {
  final copy = await lan.add(copyOf: device.file, keys: device.keys);
  final dump = await copy.dump();
  await copy.stop();
  return dump;
}
