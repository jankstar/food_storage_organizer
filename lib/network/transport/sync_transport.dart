typedef DeviceId = String;

/// Largest message in bytes (S-50).
const int maxMessageLength = 16 * 1024;

/// Why a connection ended or did not come about (B-75).
enum DisconnectReason {
  user('von dir getrennt'),
  peer('vom anderen Gerät getrennt'),
  paused('Gerät pausiert'),
  silence('keine Antwort'),
  lost('Verbindung abgebrochen'),
  setup('Aufbau fehlgeschlagen');

  const DisconnectReason(this.label);

  final String label;
}

/// Connection to one device.
sealed class PeerState {
  const PeerState(this.deviceId);

  final DeviceId deviceId;
}

class PeerConnecting extends PeerState {
  const PeerConnecting(super.deviceId);
}

class PeerConnected extends PeerState {
  const PeerConnected(super.deviceId, this.since);

  final DateTime since;
}

class PeerDisconnected extends PeerState {
  const PeerDisconnected(super.deviceId, this.reason);

  final DisconnectReason reason;
}

/// A message received from a connected device.
class PeerMessage {
  const PeerMessage(this.sender, this.bytes);

  final DeviceId sender;
  final List<int> bytes;
}

/// Exchanges messages with the connected devices (A-05). Messages arrive
/// complete, unchanged and in order as long as the connection lasts.
abstract interface class SyncTransport {
  /// Changes of the connections.
  Stream<PeerState> get peers;

  Stream<PeerMessage> get messages;

  Future<void> start();

  /// Says goodbye and closes all connections.
  Future<void> stop();

  /// Sends at most [maxMessageLength] bytes. Fails if [peer] is not connected.
  Future<void> send(DeviceId peer, List<int> message);
}
