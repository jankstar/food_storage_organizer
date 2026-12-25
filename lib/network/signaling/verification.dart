import 'dart:async';

import 'connection.dart';
import 'framing.dart';
import 'handshake.dart';
import 'handshake_result.dart';

/// A running check of a connection.
abstract interface class Verification {
  /// Never completes with an error.
  Future<HandshakeResult> get result;

  /// Closes the connection at once.
  void cancel();
}

/// Starts checking [connection].
typedef Verify = Verification Function(
  ByteConnection connection,
  DeviceCheck Function(String deviceId) checkDevice,
);

/// Longest time a check may take (S-27).
const Duration verificationTimeout = Duration(seconds: 10);

/// Runs a [Handshake] over a [ByteConnection] and closes it afterwards.
class HandshakeVerification implements Verification {
  HandshakeVerification(this._connection, this._handshake) {
    _timer = Timer(
      verificationTimeout,
      () => _abort(const Unfinished('Zeitüberschreitung')),
    );
    _subscription = _connection.input.listen(
      // Pausing keeps the messages in order while signatures are checked.
      (chunk) => _subscription.pause(_onChunk(chunk)),
      onError: (Object _) => _abort(const Unfinished('Netzfehler')),
      onDone: () => _abort(const Unfinished('Verbindung getrennt')),
    );
    _connection.send(encodeFrame(_handshake.hello()));
  }

  final ByteConnection _connection;
  final Handshake _handshake;
  final FrameDecoder _decoder = FrameDecoder();
  final Completer<HandshakeResult> _result = Completer();
  late final Timer _timer;
  late final StreamSubscription<void> _subscription;

  @override
  Future<HandshakeResult> get result => _result.future;

  @override
  void cancel() => _abort(const Unfinished('abgebrochen'));

  Future<void> _onChunk(dynamic chunk) async {
    try {
      for (final payload in _decoder.add(chunk)) {
        final step = await _handshake.receive(payload);
        if (_result.isCompleted) return;
        for (final message in step.send) {
          _connection.send(encodeFrame(message));
        }
        if (step.result case final result?) {
          _complete(result);
          unawaited(_connection.finish());
          return;
        }
      }
    } on FrameException {
      _abort(const Unfinished('ungültige Nachrichtenlänge'));
    } catch (_) {
      // Details could contain received data and must not reach the log.
      _abort(const Unfinished('interner Fehler'));
    }
  }

  void _complete(HandshakeResult result) {
    _timer.cancel();
    _result.complete(result);
  }

  void _abort(HandshakeResult result) {
    if (_result.isCompleted) return;
    _complete(result);
    _connection.abort();
  }
}
