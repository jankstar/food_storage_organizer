import '../discovery/peer.dart';

/// When this device connects on its own (S-36).
enum ConnectMode {
  automatic('Automatisch'),
  button('Button');

  const ConnectMode(this.label);

  final String label;
}

/// Decides when a peer that came online is contacted, by calling [connect] now
/// or later (O-4).
typedef ConnectTrigger = void Function(Peer peer, void Function() connect);

/// The rules of S-36 and S-38: contacts peers in automatic mode, except those
/// that were disconnected on purpose.
class ConnectPolicy {
  ConnectPolicy([this._mode = ConnectMode.automatic]);

  ConnectMode _mode;

  /// Devices one side has disconnected from on purpose.
  final Set<String> _blocked = {};

  ConnectMode get mode => _mode;

  /// Switching to automatic also lifts all blocks.
  set mode(ConnectMode value) {
    _mode = value;
    if (value == ConnectMode.automatic) _blocked.clear();
  }

  bool isBlocked(String deviceId) => _blocked.contains(deviceId);

  void block(String deviceId) => _blocked.add(deviceId);

  void unblock(String deviceId) => _blocked.remove(deviceId);

  /// A [ConnectTrigger].
  void trigger(Peer peer, void Function() connect) {
    if (_mode == ConnectMode.automatic && !_blocked.contains(peer.deviceId)) {
      connect();
    }
  }
}
