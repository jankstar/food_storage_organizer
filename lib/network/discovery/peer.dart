/// Platform of a device as announced in the `pf` attribute (S-11).
enum PeerPlatform {
  ios('ios', 'iPhone'),
  macos('macos', 'Mac');

  const PeerPlatform(this.wireName, this.label);

  /// Value used in the TXT record.
  final String wireName;

  /// Product name, the same in every language (B-72).
  final String label;

  static PeerPlatform? fromWireName(String? value) {
    for (final platform in values) {
      if (platform.wireName == value) return platform;
    }
    return null;
  }
}

/// Discovery status of a peer (S-14).
enum PeerStatus { found, online, offline }

/// Another device of the same household.
class Peer {
  const Peer({
    required this.deviceId,
    required this.platform,
    required this.status,
    this.addresses = const [],
    this.port,
    this.offlineSince,
    this.isCompatible = true,
  });

  final String deviceId;
  final PeerPlatform platform;
  final PeerStatus status;

  /// Last known addresses, IPv4 and IPv6. Empty until the service is resolved.
  final List<String> addresses;
  final int? port;

  /// Set only while [status] is [PeerStatus.offline].
  final DateTime? offlineSince;

  /// False if the device announces another protocol version. Such a device
  /// never becomes [PeerStatus.online].
  final bool isCompatible;

  /// Display name such as "iPhone · 3f2a" (B-72).
  String get label => '${platform.label} · ${deviceId.substring(0, 4)}';

  Peer asOffline(DateTime since) => Peer(
    deviceId: deviceId,
    platform: platform,
    status: PeerStatus.offline,
    addresses: addresses,
    port: port,
    offlineSince: since,
    isCompatible: isCompatible,
  );
}
