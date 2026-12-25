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

  /// Checks issuer, signature and household. [certificate] must be the text
  /// this content was read from.
  Future<bool> isValid(
    SignedText certificate, {
    required Map<String, SimplePublicKey> issuers,
    required String expectedHouseholdHash,
  }) async {
    final issuerKey = issuers[issuerId];
    return issuerKey != null &&
        await certificate.verify(SigningPurpose.certificate, issuerKey) &&
        householdHash == expectedHouseholdHash;
  }
}

/// Identity of this device: its key pair and certificate, kept in memory only.
class DeviceIdentity {
  DeviceIdentity._({
    required this.deviceId,
    required this.householdHash,
    required this.keyPair,
    required this.certificate,
  });

  final String deviceId;
  final String householdHash;
  final SimpleKeyPair keyPair;
  final SignedText certificate;

  /// Creates a new key pair and has it certified by the issuer.
  static Future<DeviceIdentity> create({
    required String deviceId,
    required String householdHash,
    required String issuerId,
    required SimpleKeyPair issuerKey,
  }) async {
    final keyPair = await Ed25519().newKeyPair();
    final membership = Membership(
      householdHash: householdHash,
      deviceId: deviceId,
      publicKey: await keyPair.extractPublicKey(),
      issuerId: issuerId,
    );
    return DeviceIdentity._(
      deviceId: deviceId,
      householdHash: householdHash,
      keyPair: keyPair,
      certificate: await membership.issue(issuerKey),
    );
  }
}
