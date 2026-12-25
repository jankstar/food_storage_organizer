import 'peer.dart';
import 'service_txt.dart';

/// How the registry classified a service.
enum Sighting {
  ownDevice,
  foreignHousehold,
  incompatibleVersion,
  found,
  online,
}

/// Keeps the list of peers (S-12, S-14, S-15). Pure logic without I/O.
class PeerRegistry {
  PeerRegistry({
    required this.ownDeviceId,
    required this.householdHash,
    required this._now,
  });

  final String ownDeviceId;
  final String householdHash;
  final DateTime Function() _now;

  /// Peers by device id, in order of first appearance.
  final Map<String, Peer> _peers = {};

  /// Visible services of this household, own service included. A "lost" event
  /// may arrive without attributes, so the name has to identify the device.
  final Map<String, String> _deviceByService = {};

  List<Peer> get peers => List.unmodifiable(_peers.values);

  Peer? peerOf(String deviceId) => _peers[deviceId];

  /// Whether the search currently sees the service of this device (S-15).
  bool get isOwnServiceVisible => _deviceByService.containsValue(ownDeviceId);

  /// Names of the visible services of a device.
  List<String> serviceNamesOf(String deviceId) => [
    for (final MapEntry(:key, :value) in _deviceByService.entries)
      if (value == deviceId) key,
  ];

  /// Handles a service that appeared, changed or was resolved.
  Sighting serviceSeen({
    required String serviceName,
    required ServiceTxt txt,
    List<String> addresses = const [],
    int port = 0,
  }) {
    final previousDevice = _deviceByService[serviceName];
    if (previousDevice != null &&
        (previousDevice != txt.deviceId ||
            txt.householdHash != householdHash)) {
      serviceLost(serviceName);
    }
    if (txt.deviceId == ownDeviceId) {
      _deviceByService[serviceName] = ownDeviceId;
      return Sighting.ownDevice;
    }
    if (txt.householdHash != householdHash) return Sighting.foreignHousehold;

    _deviceByService[serviceName] = txt.deviceId;
    final isCompatible = txt.version == protocolVersion;
    final isResolved = addresses.isNotEmpty && port > 0;
    final current = _peers[txt.deviceId];

    if (isCompatible && !isResolved && current?.status == PeerStatus.online) {
      // An attribute update without addresses does not take a peer down.
      return Sighting.online;
    }
    final status = isCompatible && isResolved
        ? PeerStatus.online
        : PeerStatus.found;
    _peers[txt.deviceId] = Peer(
      deviceId: txt.deviceId,
      platform: txt.platform,
      status: status,
      addresses: List.unmodifiable(addresses),
      port: port > 0 ? port : null,
      isCompatible: isCompatible,
    );
    if (!isCompatible) return Sighting.incompatibleVersion;
    return status == PeerStatus.online ? Sighting.online : Sighting.found;
  }

  /// Handles a service that disappeared. Returns the peer that went offline,
  /// or null if no peer is affected.
  Peer? serviceLost(String serviceName) {
    final deviceId = _deviceByService.remove(serviceName);
    // The device may still be visible under another name after a rename.
    if (deviceId == null || _deviceByService.containsValue(deviceId)) {
      return null;
    }
    final peer = _peers[deviceId];
    if (peer == null || peer.status == PeerStatus.offline) return null;
    return _peers[deviceId] = peer.asOffline(_now());
  }

  /// Marks every peer as offline and forgets all visible services.
  void markAllOffline() {
    _deviceByService.clear();
    final since = _now();
    _peers.updateAll(
      (_, peer) =>
          peer.status == PeerStatus.offline ? peer : peer.asOffline(since),
    );
  }

  /// Removes all offline entries (B-73), except those that [keep] selects.
  void removeOffline({bool Function(String deviceId)? keep}) =>
      _peers.removeWhere(
        (deviceId, peer) =>
            peer.status == PeerStatus.offline &&
            !(keep?.call(deviceId) ?? false),
      );
}
