import 'membership.dart';
import 'signed_text.dart';

/// Why a device was rejected (S-29, B-74).
enum RejectReason { certificate, signature, deviceId, byPeer }

/// Outcome of checking one connection.
sealed class HandshakeResult {
  const HandshakeResult();
}

/// The peer proved its identity.
class Trusted extends HandshakeResult {
  const Trusted({this.isManual = false, this.peer, this.certificate});

  /// Whether the user of the peer asked for this connection (S-47).
  final bool isManual;

  /// Checked content of [certificate]. Null only in tests that script the
  /// check.
  final Membership? peer;
  final SignedText? certificate;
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
