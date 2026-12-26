import 'dart:convert';

import 'package:cryptography/dart.dart';

import 'peer.dart';

/// Protocol version announced by this app. 2: `hello` carries the chain to the
/// founder (S-48).
const int protocolVersion = 2;

/// Returns the first 16 hex characters of SHA-256 of [householdId] (S-11).
String householdHashOf(String householdId) => const DartSha256()
    .hashSync(utf8.encode(householdId))
    .bytes
    .take(8)
    .map((b) => b.toRadixString(16).padLeft(2, '0'))
    .join();

/// Attributes of the mDNS service (S-11).
class ServiceTxt {
  const ServiceTxt({
    required this.version,
    required this.householdHash,
    required this.deviceId,
    required this.platform,
  });

  final int version;
  final String householdHash;
  final String deviceId;
  final PeerPlatform platform;

  static final _hashPattern = RegExp(r'^[0-9a-f]{16}$');
  static final _uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  /// Reads the attributes. Returns null if a value is missing or malformed.
  static ServiceTxt? tryParse(Map<String, String> attributes) {
    final version = int.tryParse(attributes['v'] ?? '');
    final householdHash = attributes['hh'] ?? '';
    final deviceId = attributes['dev'] ?? '';
    final platform = PeerPlatform.fromWireName(attributes['pf']);
    if (version == null ||
        version < 1 ||
        platform == null ||
        !_hashPattern.hasMatch(householdHash) ||
        !_uuidPattern.hasMatch(deviceId)) {
      return null;
    }
    return ServiceTxt(
      version: version,
      householdHash: householdHash,
      deviceId: deviceId,
      platform: platform,
    );
  }

  Map<String, String> toAttributes() => {
    'v': '$version',
    'hh': householdHash,
    'dev': deviceId,
    'pf': platform.wireName,
  };

  /// Service name: `fso-` plus the first 8 characters of the device id.
  String get serviceName => 'fso-${deviceId.substring(0, 8)}';
}
