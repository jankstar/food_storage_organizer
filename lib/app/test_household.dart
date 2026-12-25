import 'package:cryptography/cryptography.dart';

import '../network/signaling/membership.dart';

// TEST ONLY. Everything in this file is public and protects nothing. It is
// replaced by pairing in stage 3.

/// Fixed household id for stage 1.
const String testHouseholdId = '7d0f4c52-6b1e-4a7e-9a35-2f8c1b6e0d94';

/// Device id under which the test key issues certificates.
const String testIssuerId = '00000000-0000-4000-8000-00000000f50a';

/// Seed of the TEST key that certifies every device in stage 1.
final List<int> _testIssuerSeed = 'fso TEST issuer, protects nothing'.codeUnits
    .sublist(0, 32);

/// Simulates a foreign device that announces the same household:
/// `--dart-define=FOREIGN_DEVICE=true`.
const bool isForeignDevice = bool.fromEnvironment('FOREIGN_DEVICE');

/// Issuers whose certificates are accepted.
Future<Map<String, SimplePublicKey>> testIssuers() async {
  final key = await Ed25519().newKeyPairFromSeed(_testIssuerSeed);
  return {testIssuerId: await key.extractPublicKey()};
}

/// Creates the identity of this device. With [foreign], the certificate is
/// signed by a random key instead of the test key.
Future<DeviceIdentity> createTestIdentity({
  required String deviceId,
  required String householdHash,
  bool foreign = isForeignDevice,
}) async => DeviceIdentity.create(
  deviceId: deviceId,
  householdHash: householdHash,
  issuerId: testIssuerId,
  issuerKey: foreign
      ? await Ed25519().newKeyPair()
      : await Ed25519().newKeyPairFromSeed(_testIssuerSeed),
);
