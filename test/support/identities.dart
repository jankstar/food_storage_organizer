import 'package:cryptography/cryptography.dart';
import 'package:food_storage_organizer/network/signaling/membership.dart';

import 'fakes.dart';

const issuerId = '99999999-0000-4000-8000-000000000009';

/// Real keys for tests of the check itself.
class TestKeys {
  TestKeys._(this.issuer, this.issuers);

  final SimpleKeyPair issuer;
  final Map<String, SimplePublicKey> issuers;

  static Future<TestKeys> create() async {
    final issuer = await Ed25519().newKeyPair();
    return TestKeys._(issuer, {issuerId: await issuer.extractPublicKey()});
  }

  Future<DeviceIdentity> identity(
    String deviceId, {
    String? householdHash,
    String issuedBy = issuerId,
    SimpleKeyPair? issuerKey,
  }) => DeviceIdentity.create(
    deviceId: deviceId,
    householdHash: householdHash ?? household,
    issuerId: issuedBy,
    issuerKey: issuerKey ?? issuer,
  );
}
