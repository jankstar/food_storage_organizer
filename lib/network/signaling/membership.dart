import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'signed_text.dart';

/// Content of a membership certificate (S-28).
class Membership {
  const Membership({
    required this.householdHash,
    required this.deviceId,
    required this.publicKey,
    required this.issuerId,
  });

  final String householdHash;
  final String deviceId;
  final SimplePublicKey publicKey;

  /// Device id of the issuer.
  final String issuerId;

  /// Creates a certificate signed by the issuer.
  Future<SignedText> issue(SimpleKeyPair issuerKey) => SignedText.sign(
    SigningPurpose.certificate,
    jsonEncode({
      'hh': householdHash,
      'dev': deviceId,
      'pub': base64Encode(publicKey.bytes),
      'iss': issuerId,
    }),
    issuerKey,
  );

  /// Reads the content without checking it. Returns null if it is malformed.
  static Membership? tryParse(SignedText certificate) {
    final json = decodeJsonObject(certificate.body);
    if (json == null) return null;
    final publicKey = decodeBase64(json['pub'], length: 32);
    if (json
        case {
          'hh': final String householdHash,
          'dev': final String deviceId,
          'iss': final String issuerId,
        }
        when publicKey != null) {
      return Membership(
        householdHash: householdHash,
        deviceId: deviceId,
        publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519),
        issuerId: issuerId,
      );
    }
    return null;
  }
}

/// Largest number of certificates from a device to the founder (S-48).
const int maxChainLength = 16;

/// The device that created the household. It certifies itself (S-48).
class Founder {
  const Founder({required this.deviceId, required this.publicKey});

  final String deviceId;
  final SimplePublicKey publicKey;
}

/// Checks [chain], which leads from the certificate of a device to the one of
/// the founder: length, every signature and the household in every link, and
/// at the end the stored [founder] (S-48). Returns the content of the first
/// certificate, or null if anything is wrong.
Future<Membership?> verifyChain(
  List<SignedText> chain, {
  required Founder founder,
  required String householdHash,
}) async {
  if (chain.isEmpty || chain.length > maxChainLength) return null;
  final links = <Membership>[];
  for (final certificate in chain) {
    final link = Membership.tryParse(certificate);
    if (link == null || link.householdHash != householdHash) return null;
    links.add(link);
  }
  final last = links.last;
  if (last.deviceId != founder.deviceId ||
      last.publicKey != founder.publicKey) {
    return null;
  }
  for (final (index, link) in links.indexed) {
    // The founder is its own issuer.
    final issuer = index + 1 < links.length ? links[index + 1] : last;
    if (link.issuerId != issuer.deviceId ||
        !await chain[index].verify(
          SigningPurpose.certificate,
          issuer.publicKey,
        )) {
      return null;
    }
  }
  return links.first;
}

/// Reads a list of certificates, or returns null if it is malformed or too
/// long. Checks no signature.
List<SignedText>? parseChain(Object? json) {
  if (json is! List || json.isEmpty || json.length > maxChainLength) {
    return null;
  }
  final chain = <SignedText>[];
  for (final entry in json) {
    final certificate = SignedText.tryParse(entry);
    if (certificate == null) return null;
    chain.add(certificate);
  }
  return chain;
}

/// Identity of this device in its household.
class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.householdHash,
    required this.keyPair,
    required this.chain,
    required this.founder,
  });

  final String deviceId;
  final String householdHash;
  final SimpleKeyPair keyPair;

  /// From the own certificate to the one of the founder.
  final List<SignedText> chain;
  final Founder founder;

  /// The identity of the device that creates a household.
  static Future<DeviceIdentity> found({
    required String deviceId,
    required String householdHash,
    required SimpleKeyPair keyPair,
  }) async {
    final publicKey = await keyPair.extractPublicKey();
    final certificate = await Membership(
      householdHash: householdHash,
      deviceId: deviceId,
      publicKey: publicKey,
      issuerId: deviceId,
    ).issue(keyPair);
    return DeviceIdentity(
      deviceId: deviceId,
      householdHash: householdHash,
      keyPair: keyPair,
      chain: [certificate],
      founder: Founder(deviceId: deviceId, publicKey: publicKey),
    );
  }

  /// Whether the chain of another device would still be short enough.
  bool get canAdmit => chain.length < maxChainLength;

  /// Certifies another device. Returns its chain.
  Future<List<SignedText>> admit(
    String deviceId,
    SimplePublicKey publicKey,
  ) async {
    if (!canAdmit) throw StateError('The chain is too long');
    final certificate = await Membership(
      householdHash: householdHash,
      deviceId: deviceId,
      publicKey: publicKey,
      issuerId: this.deviceId,
    ).issue(keyPair);
    return [certificate, ...chain];
  }
}
