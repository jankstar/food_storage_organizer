import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';

import '../../core/member_color.dart';
import '../../core/names.dart';
import '../../core/uuid.dart';
import '../../network/discovery/peer.dart';
import '../../network/pairing/pairing_inviter.dart';
import '../../network/pairing/pairing_messages.dart';
import '../../network/signaling/membership.dart';
import '../../network/signaling/signed_text.dart';
import '../db/app_database.dart';
import '../db/change_log.dart';
import '../db/raw_columns.dart';
import 'household.dart';
import 'settings_repository.dart';
import 'shopping_item.dart';

/// Reads and writes household, members and devices.
class HouseholdRepository {
  HouseholdRepository(this._database, this._log, this._settings);

  static const _memberType = 'member';
  static const _deviceType = 'device';

  final AppDatabase _database;
  final ChangeLog _log;
  final SettingsRepository _settings;

  /// The household of this device, or null. Throws if the row is damaged.
  Future<StoredHousehold?> load() async {
    final row = await _database.select(_database.households).getSingleOrNull();
    if (row == null) return null;
    final chain = parseChain(jsonDecode(row.chain));
    if (chain == null) throw StateError('Malformed chain in the database');
    return StoredHousehold(
      id: row.id,
      founder: Founder(
        deviceId: row.founderId,
        publicKey: _keyOf(row.founderKey),
      ),
      chain: chain,
    );
  }

  /// The current state, then every change.
  Stream<HouseholdOverview> watch() => _database
      .customSelect(
        'SELECT 1',
        readsFrom: {
          _database.households,
          _database.members,
          _database.devices,
          _database.settings,
        },
      )
      .watch()
      .asyncMap((_) => overview());

  Future<HouseholdOverview> overview() => _database.transaction(() async {
    final household = await _database
        .select(_database.households)
        .getSingleOrNull();
    if (household == null) {
      return HouseholdOverview(
        hasHousehold: false,
        needsReadmission: await _settings.formerHousehold() != null,
        members: const [],
        unassigned: const [],
      );
    }
    final members = await _members();
    final memberIds = {for (final member in members) member.id};
    final devices = [
      for (final row in await _devices())
        if (!row.removed)
          HouseholdDevice(
            id: row.id,
            memberId: memberIds.contains(row.memberId) ? row.memberId : null,
            name: row.name,
            platform: PeerPlatform.fromWireName(row.platform),
            isOwn: row.id == _log.deviceId,
          ),
    ];
    return HouseholdOverview(
      hasHousehold: true,
      needsReadmission: false,
      members: [
        for (final member in members)
          HouseholdMember(
            id: member.id,
            name: member.name,
            color: member.color,
            devices: [
              for (final device in devices)
                if (device.memberId == member.id) device,
            ],
          ),
      ],
      unassigned: [
        for (final device in devices)
          if (device.memberId == null) device,
      ],
    );
  });

  /// Ids of the removed devices, then every change (S-07).
  Stream<Set<String>> watchRemoved() =>
      (_database.select(_database.devices)
            ..where((d) => d.removed & d.deleted.not()))
          .map((row) => row.id)
          .watch()
          .map((ids) => ids.toSet());

  /// Products that are not deleted, and entries on the shopping list.
  Future<OwnData> ownData() => _database.transaction(() async {
    final products = _database.products;
    final items = _database.shoppingItems;
    return (
      products: await products.count(where: (p) => p.deleted.not()).getSingle(),
      entries: await items
          .count(
            where: (i) =>
                i.deleted.not() &
                i.status.equals(ShoppingStatus.done.code).not(),
          )
          .getSingle(),
    );
  });

  /// Creates a household with this device as its founder. All data stay and
  /// become part of it (S-08).
  Future<StoredHousehold> create({
    required String id,
    required DeviceIdentity identity,
    required String memberName,
    required String deviceName,
    required PeerPlatform platform,
  }) => _log.write((record) async {
    if (await load() != null) throw StateError('There is a household already');
    await _retireOldHousehold(record, keep: const {});
    final household = StoredHousehold(
      id: id,
      founder: identity.founder,
      chain: identity.chain,
    );
    await _storeHousehold(household);
    await _addDevice(
      record,
      id: identity.deviceId,
      memberId: await _addMember(record, memberName),
      name: deviceName,
      platform: platform,
      publicKey: identity.founder.publicKey,
      certificate: identity.chain.first,
      addedBy: identity.deviceId,
    );
    return household;
  });

  /// Saves a device this one has admitted, and returns the lists it gets
  /// (S-05).
  Future<({List<MemberInfo> members, List<DeviceInfo> devices})> admit(
    PairRequest request,
    SignedText certificate,
    DeviceOwner owner,
  ) => _log.write((record) async {
    await _addDevice(
      record,
      id: request.deviceId,
      memberId: switch (owner) {
        ExistingMember(:final memberId) => memberId,
        NewMember(:final name) => await _addMember(record, name),
      },
      name: request.name,
      platform: request.platform,
      publicKey: request.publicKey,
      certificate: certificate,
      addedBy: _log.deviceId,
    );
    return (
      members: [
        for (final row in await _members())
          MemberInfo(id: row.id, name: row.name, color: row.color),
      ],
      devices: [
        for (final row in await _devices())
          DeviceInfo(
            id: row.id,
            publicKey: _keyOf(row.publicKey),
            certificate: SignedText.tryParse(jsonDecode(row.certificate))!,
            addedBy: row.addedBy,
            memberId: row.memberId,
            name: row.name,
            platform: PeerPlatform.fromWireName(row.platform),
            isRemoved: row.removed,
          ),
      ],
    );
  });

  /// Joins a household. With [startEmpty], the own data are deleted in the
  /// same transaction (S-08). What [accept] brings is in the log of the other
  /// devices, so it is saved without entries and field clocks (S-05).
  Future<StoredHousehold> join(PairAccept accept, {required bool startEmpty}) =>
      _log.write((record) async {
        if (await load() != null) {
          throw StateError('There is a household already');
        }
        if (startEmpty) await _deleteData();
        final isSame = await _settings.formerHousehold() == accept.householdId;
        if (!isSame) {
          await _retireOldHousehold(
            // Without the log, the others never get to know the old ones.
            startEmpty ? null : record,
            keep: {
              for (final member in accept.members) member.id,
              for (final device in accept.devices) device.id,
            },
          );
        }
        for (final member in accept.members) {
          await _saveUnlogged(_database.members, _memberType, member.id, {
            'name': member.name,
            'color': member.color,
          }, keepsExisting: isSame);
        }
        for (final device in accept.devices) {
          await _saveUnlogged(_database.devices, _deviceType, device.id, {
            'member_id': device.memberId,
            'name': device.name,
            'platform': device.platform?.wireName,
            'public_key': base64Encode(device.publicKey.bytes),
            'certificate': jsonEncode(device.certificate.toJson()),
            'added_by': device.addedBy,
            'removed': device.isRemoved,
          }, keepsExisting: isSame);
        }
        final household = StoredHousehold(
          id: accept.householdId,
          founder: accept.founder,
          chain: accept.chain,
        );
        await _storeHousehold(household);
        await _settings.clearFormerHousehold();
        return household;
      });

  /// Adds a device that proved its membership and is not in the list yet. The
  /// synchronization brings the rest, so there is no entry in the log (S-06).
  Future<void> addUnknown(Membership membership, SignedText certificate) =>
      _database.transaction(() async {
        final row = await (_database.select(
          _database.devices,
        )..where((d) => d.id.equals(membership.deviceId))).getSingleOrNull();
        if (row != null && !row.deleted) return;
        await _saveUnlogged(
          _database.devices,
          _deviceType,
          membership.deviceId,
          {
            'member_id': null,
            'name': null,
            'platform': null,
            'public_key': base64Encode(membership.publicKey.bytes),
            'certificate': jsonEncode(certificate.toJson()),
            'added_by': membership.issuerId,
            'removed': false,
          },
          keepsExisting: false,
        );
      });

  Future<List<MemberRow>> _members() =>
      (_database.select(_database.members)
            ..where((m) => m.deleted.not())
            ..orderBy([
              (m) => OrderingTerm.asc(m.name.lower()),
              (m) => OrderingTerm.asc(m.id),
            ]))
          .get();

  Future<List<DeviceRow>> _devices() =>
      (_database.select(_database.devices)
            ..where((d) => d.deleted.not())
            ..orderBy([
              (d) => OrderingTerm.asc(d.name.lower()),
              (d) => OrderingTerm.asc(d.id),
            ]))
          .get();

  Future<String> _addMember(RecordChange record, String name) async {
    final id = generateUuid();
    final fields = {
      'name': normalizeName(name),
      'color': MemberColor.next([
        for (final member in await _members()) member.color,
      ]).code,
    };
    if (fields['name']!.isEmpty) throw ArgumentError('The name is empty');
    await _database
        .into(_database.members)
        .insert(rawColumns({...fields, 'id': id}));
    record(type: _memberType, objectId: id, fields: fields);
    return id;
  }

  Future<void> _addDevice(
    RecordChange record, {
    required String id,
    required String memberId,
    required String name,
    required PeerPlatform platform,
    required SimplePublicKey publicKey,
    required SignedText certificate,
    required String addedBy,
  }) async {
    final fields = {
      'member_id': memberId,
      'name': normalizeName(name),
      'platform': platform.wireName,
      'public_key': base64Encode(publicKey.bytes),
      'certificate': jsonEncode(certificate.toJson()),
      'added_by': addedBy,
      // It may have been here before.
      'removed': false,
      'deleted': false,
    };
    await _database
        .into(_database.devices)
        .insertOnConflictUpdate(rawColumns({...fields, 'id': id}));
    record(type: _deviceType, objectId: id, fields: fields);
  }

  Future<void> _storeHousehold(StoredHousehold household) => _database
      .into(_database.households)
      .insert(
        HouseholdsCompanion.insert(
          id: household.id,
          founderId: household.founder.deviceId,
          founderKey: base64Encode(household.founder.publicKey.bytes),
          chain: jsonEncode([for (final c in household.chain) c.toJson()]),
        ),
      );

  /// Marks members and devices of an earlier household as deleted, except
  /// those in [keep] (A-23). Without [record], there is no entry in the log.
  Future<void> _retireOldHousehold(
    RecordChange? record, {
    required Set<String> keep,
  }) async {
    for (final (type, table, ids) in [
      (
        _memberType,
        _database.members as TableInfo<Table, Object?>,
        [for (final row in await _members()) row.id],
      ),
      (
        _deviceType,
        _database.devices as TableInfo<Table, Object?>,
        [for (final row in await _devices()) row.id],
      ),
    ]) {
      for (final id in ids) {
        if (keep.contains(id)) continue;
        await _database.customUpdate(
          'UPDATE ${table.actualTableName} SET deleted = 1 WHERE id = ?',
          variables: [Variable(id)],
          updates: {table},
        );
        record?.call(type: type, objectId: id, fields: {'deleted': true});
      }
    }
    await _settings.clearFormerHousehold();
  }

  /// Settings of this device stay. The storage locations are as after the
  /// first start.
  Future<void> _deleteData() async {
    for (final table in <TableInfo<Table, Object?>>[
      _database.shoppingItems,
      _database.productEans,
      _database.products,
      _database.storageLocations,
      _database.changes,
      _database.fieldClocks,
    ]) {
      await _database.delete(table).go();
    }
    await _database.insertDefaultLocations();
  }

  /// Needs the type of the rows, since the table checks it.
  Future<void> _saveUnlogged<Row>(
    TableInfo<Table, Row> table,
    String type,
    String id,
    Map<String, Object?> fields, {
    required bool keepsExisting,
  }) async {
    await _database
        .into(table)
        .insert(
          rawColumns({...fields, 'deleted': false, 'id': id}),
          mode: keepsExisting
              ? InsertMode.insertOrIgnore
              : InsertMode.insertOrReplace,
        );
    if (keepsExisting) return;
    // A later synchronization must not take the entries of the others for
    // outdated.
    await (_database.delete(
      _database.fieldClocks,
    )..where((c) => c.type.equals(type) & c.objectId.equals(id))).go();
  }

  static SimplePublicKey _keyOf(String text) =>
      SimplePublicKey(base64Decode(text), type: KeyPairType.ed25519);
}
