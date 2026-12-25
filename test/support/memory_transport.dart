import 'dart:async';

import 'package:food_storage_organizer/network/transport/sync_transport.dart';

/// [SyncTransport] in memory (A-05). All started transports of a
/// [MemoryNetwork] are connected with each other.
class MemoryNetwork {
  final Map<DeviceId, MemoryTransport> _started = {};

  /// Changes messages on their way.
  List<int> Function(List<int> message) tamper = (message) => message;

  MemoryTransport add(DeviceId deviceId) => MemoryTransport._(this, deviceId);
}

class MemoryTransport implements SyncTransport {
  MemoryTransport._(this._network, this.deviceId);

  final MemoryNetwork _network;
  final DeviceId deviceId;
  final StreamController<PeerState> _peers = StreamController.broadcast();
  final StreamController<PeerMessage> _messages = StreamController.broadcast();

  @override
  Stream<PeerState> get peers => _peers.stream;

  @override
  Stream<PeerMessage> get messages => _messages.stream;

  @override
  Future<void> start() async {
    if (_network._started.containsKey(deviceId)) return;
    final now = DateTime.now();
    for (final other in _network._started.values) {
      other._peers.add(PeerConnected(deviceId, now));
      _peers.add(PeerConnected(other.deviceId, now));
    }
    _network._started[deviceId] = this;
  }

  @override
  Future<void> stop() async {
    if (_network._started.remove(deviceId) == null) return;
    for (final other in _network._started.values) {
      other._peers.add(PeerDisconnected(deviceId, DisconnectReason.paused));
    }
  }

  @override
  Future<void> send(DeviceId peer, List<int> message) async {
    final other = _network._started[peer];
    if (other == null || !_network._started.containsKey(deviceId)) {
      throw StateError('Not connected');
    }
    if (message.length > maxMessageLength) {
      throw ArgumentError.value(message.length, 'message', 'Too long');
    }
    other._messages.add(PeerMessage(deviceId, _network.tamper(message)));
  }
}
