import 'package:cryptography/cryptography.dart';
import 'package:food_storage_organizer/network/signaling/membership.dart';

import 'fakes.dart';

const issuerId = '99999999-0000-4000-8000-000000000009';

/// A household with real keys, for tests of the check itself.
class TestKeys {
  TestKeys._(this.founder);

  /// The device [issuerId], which certifies all others.
  final DeviceIdentity founder;

  static Future<TestKeys> create({String? householdHash}) async => TestKeys._(
    await DeviceIdentity.found(
      deviceId: issuerId,
      householdHash: householdHash ?? household,
      keyPair: await Ed25519().newKeyPair(),
    ),
  );

  Future<DeviceIdentity> identity(String deviceId) =>
      admitted(founder, deviceId);
}

/// A new device with a key of its own, certified by [by].
Future<DeviceIdentity> admitted(DeviceIdentity by, String deviceId) async {
  final keyPair = await Ed25519().newKeyPair();
  return DeviceIdentity(
    deviceId: deviceId,
    householdHash: by.householdHash,
    keyPair: keyPair,
    chain: await by.admit(deviceId, await keyPair.extractPublicKey()),
    founder: by.founder,
  );
}
