/// Why a device was rejected (S-29, B-74).
enum RejectReason {
  certificate('Ausweis ungültig'),
  signature('Signatur ungültig'),
  deviceId('Geräte-ID passt nicht'),
  byPeer('Vom anderen Gerät abgewiesen');

  const RejectReason(this.label);

  final String label;
}

/// Outcome of checking one connection.
sealed class HandshakeResult {
  const HandshakeResult();
}

/// The peer proved its identity.
class Trusted extends HandshakeResult {
  const Trusted({this.isManual = false});

  /// Whether the user of the peer asked for this connection (S-47).
  final bool isManual;
}

/// The peer failed the check, or refused this device.
class Rejected extends HandshakeResult {
  const Rejected(this.reason);

  final RejectReason reason;
}

/// The peer speaks another protocol version (S-17).
class IncompatibleVersion extends HandshakeResult {
  const IncompatibleVersion();
}

/// The check did not finish: network error, timeout or malformed data. Says
/// nothing about the identity of the peer.
class Unfinished extends HandshakeResult {
  const Unfinished(this.reason);

  /// Fixed text. Never contains received data.
  final String reason;
}
