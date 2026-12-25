import 'handshake_result.dart';
import 'signaling_message.dart';

/// Signed messages with a trusted peer over the open TCP connection.
abstract interface class SignalingChannel {
  String get remoteAddress;

  /// Starts delivery. Messages received before are kept until then. May be
  /// called once.
  ///
  /// [onClosed] reports that the other side or an error ended the connection.
  /// It is not called after [finish] or [abort].
  void listen({
    required void Function(SignalingMessage message) onMessage,
    required void Function(HandshakeResult reason) onClosed,
  });

  /// Sends [message]. Ignored once closed.
  void send(SignalingMessage message);

  /// Sends what is pending, then closes.
  Future<void> finish();

  /// Closes at once.
  void abort();
}
