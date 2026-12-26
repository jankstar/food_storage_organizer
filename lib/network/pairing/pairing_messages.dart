import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../../core/names.dart';
import '../../core/uuid.dart';
import '../discovery/peer.dart';
import '../signaling/membership.dart';
import '../signaling/signed_text.dart';

/// Length of the random value in a request.
const int requestNonceLength = 32;

/// A device asks to be admitted (S-03).
class PairRequest {
  const PairRequest({
    required this.deviceId,
    required this.name,
    required this.platform,
    required this.publicKey,
    required this.nonce,
  });

  static const type = 'pair_request';

  final String deviceId;
  final String name;
  final PeerPlatform platform;
  final SimplePublicKey publicKey;

  /// Random value in base64. The answer repeats it.
  final String nonce;

  bool isFromSameDevice(PairRequest other) =>
      deviceId == other.deviceId && publicKey == other.publicKey;

  bool isSame(PairRequest other) =>
      isFromSameDevice(other) && nonce == other.nonce;

  Map<String, Object?> toJson({required String to}) => {
    'type': type,
    'from': deviceId,
    'to': to,
    'name': name,
    'pf': platform.wireName,
    'pub': base64Encode(publicKey.bytes),
    'nonce': nonce,
  };

  /// Returns null if a value is missing or malformed.
  static PairRequest? tryParse(Object? json, {required String to}) {
    if (json case {
      'type': type,
      'from': final String deviceId,
      'to': final String receiver,
      'name': final String name,
      'pf': final String platformName,
      'pub': final String publicKeyText,
      'nonce': final String nonce,
    }) {
      final platform = PeerPlatform.fromWireName(platformName);
      final publicKey = decodeBase64(publicKeyText, length: 32);
      final cleanName = _cleanName(name);
      if (receiver != to ||
          !isUuid(deviceId) ||
          deviceId == to ||
          platform == null ||
          publicKey == null ||
          cleanName == null ||
          decodeBase64(nonce, length: requestNonceLength) == null) {
        return null;
      }
      return PairRequest(
        deviceId: deviceId,
        name: cleanName,
        platform: platform,
        publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519),
        nonce: nonce,
      );
    }
    return null;
  }
}

/// A name of another device, or null if it cannot be shown.
String? _cleanName(String name) {
  final clean = normalizeName(
    name.replaceAll(RegExp(r'\p{C}', unicode: true), ''),
  );
  return clean.isEmpty || isNameTooLong(clean) ? null : clean;
}

/// A member as transferred to a new device.
class MemberInfo {
  const MemberInfo({required this.id, required this.name, required this.color});

  final String id;
  final String name;
  final String color;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'color': color};

  static MemberInfo? tryParse(Object? json) {
    if (json
        case {
          'id': final String id,
          'name': final String name,
          'color': final String color,
        }
        when isUuid(id)) {
      final cleanName = _cleanName(name);
      return cleanName == null
          ? null
          : MemberInfo(id: id, name: cleanName, color: color);
    }
    return null;
  }
}

/// A device as transferred to a new device. What is not known yet is null
/// (S-06).
class DeviceInfo {
  const DeviceInfo({
    required this.id,
    required this.publicKey,
    required this.certificate,
    required this.addedBy,
    this.memberId,
    this.name,
    this.platform,
    this.isRemoved = false,
  });

  final String id;
  final SimplePublicKey publicKey;
  final SignedText certificate;
  final String addedBy;
  final String? memberId;
  final String? name;
  final PeerPlatform? platform;
  final bool isRemoved;

  Map<String, Object?> toJson() => {
    'id': id,
    'pub': base64Encode(publicKey.bytes),
    'cert': certificate.toJson(),
    'by': addedBy,
    'member': ?memberId,
    'name': ?name,
    'pf': ?platform?.wireName,
    if (isRemoved) 'removed': true,
  };

  static DeviceInfo? tryParse(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final id = json['id'];
    final publicKey = decodeBase64(json['pub'], length: 32);
    final certificate = SignedText.tryParse(json['cert']);
    final addedBy = json['by'];
    final memberId = json['member'];
    final name = json['name'];
    final platform = json['pf'];
    if (id is! String ||
        !isUuid(id) ||
        publicKey == null ||
        certificate == null ||
        addedBy is! String ||
        memberId is! String? ||
        name is! String? ||
        platform is! String?) {
      return null;
    }
    return DeviceInfo(
      id: id,
      publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519),
      certificate: certificate,
      addedBy: addedBy,
      memberId: memberId,
      name: name == null ? null : _cleanName(name),
      platform: PeerPlatform.fromWireName(platform),
      isRemoved: json['removed'] == true,
    );
  }
}

/// Everything a new device needs to belong to the household (S-05).
class PairAccept {
  const PairAccept({
    required this.householdId,
    required this.chain,
    required this.founder,
    required this.members,
    required this.devices,
  });

  static const type = 'pair_accept';

  final String householdId;

  /// From the certificate of the new device to the one of the founder.
  final List<SignedText> chain;
  final Founder founder;
  final List<MemberInfo> members;
  final List<DeviceInfo> devices;

  Map<String, Object?> toJson() => {
    'household': householdId,
    'chain': [for (final link in chain) link.toJson()],
    'founder': {
      'dev': founder.deviceId,
      'pub': base64Encode(founder.publicKey.bytes),
    },
    'members': [for (final member in members) member.toJson()],
    'devices': [for (final device in devices) device.toJson()],
  };

  /// Reads the content without checking the chain. Returns null if anything is
  /// missing or malformed.
  static PairAccept? tryParse(Map<String, Object?> json) {
    final chain = parseChain(json['chain']);
    if (json
        case {
          'household': final String householdId,
          'founder': {
            'dev': final String founderId,
            'pub': final String founderKeyText,
          },
          'members': final List<Object?> members,
          'devices': final List<Object?> devices,
        }
        when chain != null) {
      final founderKey = decodeBase64(founderKeyText, length: 32);
      final memberInfos = members.map(MemberInfo.tryParse).toList();
      final deviceInfos = devices.map(DeviceInfo.tryParse).toList();
      if (founderKey == null ||
          memberInfos.contains(null) ||
          deviceInfos.contains(null)) {
        return null;
      }
      return PairAccept(
        householdId: householdId,
        chain: chain,
        founder: Founder(
          deviceId: founderId,
          publicKey: SimplePublicKey(founderKey, type: KeyPairType.ed25519),
        ),
        members: memberInfos.nonNulls.toList(),
        devices: deviceInfos.nonNulls.toList(),
      );
    }
    return null;
  }
}

/// Why a device is not admitted (S-05).
enum PairRejectReason {
  expired,
  used,
  declined;

  static const type = 'pair_reject';
}
