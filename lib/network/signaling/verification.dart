import 'dart:async';
import 'dart:typed_data';

import 'connection.dart';
import 'framing.dart';
import 'handshake.dart';
import 'handshake_result.dart';
import 'signaling_channel.dart';
import 'signaling_message.dart';

/// A running check of a connection.
abstract interface class Verification {
  /// Never completes with an error.
  Future<HandshakeResult> get result;

  /// The connection to the checked peer. Only available after [Trusted]; then
  /// the receiver of the result has to close it.
  SignalingChannel get channel;

  /// Closes the connection at once.
  void cancel();
}

/// Starts checking [connection]. [isManual] tells whether the own user asked
/// for it, [isIncoming] whether the other device made it.
typedef Verify = Verification Function(
  ByteConnection connection,
  DeviceCheck Function(String deviceId) checkDevice,
  bool Function(String deviceId) isManual, {
  required bool isIncoming,
});

/// Longest time a check may take (S-27).
const Duration verificationTimeout = Duration(seconds: 10);

/// Runs a [Handshake] over a [ByteConnection]. A trusted connection stays open
/// as [SignalingChannel], any other is closed.
class HandshakeVerification implements Verification, SignalingChannel {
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
  late final StreamSubscription<Uint8List> _subscription;

  bool _isClosed = false;

  // Used once the peer is trusted.
  final List<SignalingMessage> _early = [];
  HandshakeResult? _closeReason;
  void Function(SignalingMessage message)? _onMessage;
  void Function(HandshakeResult reason)? _onClosed;
  Future<void> _sending = Future.value();

  @override
  Future<HandshakeResult> get result => _result.future;

  @override
  SignalingChannel get channel => this;

  @override
  String get remoteAddress => _connection.remoteAddress;

  @override
  void cancel() {
    _onClosed = null;
    _abort(const Unfinished('abgebrochen'));
  }

  @override
  void abort() => cancel();

  @override
  void listen({
    required void Function(SignalingMessage message) onMessage,
    required void Function(HandshakeResult reason) onClosed,
  }) {
    _onMessage = onMessage;
    _onClosed = onClosed;
    // Not before the caller has finished its own setup.
    scheduleMicrotask(() {
      final early = _early.toList();
      _early.clear();
      early.forEach(onMessage);
      _reportClosed();
    });
  }

  @override
  void send(SignalingMessage message) {
    // One after the other, since every message carries the next number.
    _sending = _sending.then((_) async {
      if (_isClosed) return;
      try {
        final payload = await _handshake.sign(message);
        if (!_isClosed) _connection.send(encodeFrame(payload));
      } catch (_) {
        _abort(const Unfinished('interner Fehler'));
      }
    });
  }

  @override
  Future<void> finish() async {
    _onClosed = null;
    await _sending;
    if (_isClosed) return;
    _isClosed = true;
    await _connection.finish();
  }

  Future<void> _onChunk(Uint8List chunk) async {
    try {
      for (final payload in _decoder.add(chunk)) {
        if (_isClosed) return;
        final step = await _handshake.receive(payload);
        if (_isClosed) return;
        for (final message in step.send) {
          _connection.send(encodeFrame(message));
        }
        if (step.message case final message?) _deliver(message);
        switch (step.result) {
          case null:
            break;
          case final Trusted result:
            _timer.cancel();
            _result.complete(result);
          case final failure:
            _close(failure);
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

  void _deliver(SignalingMessage message) {
    final onMessage = _onMessage;
    // The early ones are delivered first.
    if (onMessage == null || _early.isNotEmpty) {
      _early.add(message);
    } else {
      onMessage(message);
    }
  }

  void _abort(HandshakeResult reason) {
    if (_isClosed) return;
    _close(reason);
    _connection.abort();
  }

  void _close(HandshakeResult reason) {
    _isClosed = true;
    _timer.cancel();
    if (!_result.isCompleted) {
      _result.complete(reason);
      return;
    }
    _closeReason = reason;
    if (_early.isEmpty) _reportClosed();
  }

  void _reportClosed() {
    final onClosed = _onClosed;
    final reason = _closeReason;
    if (onClosed == null || reason == null) return;
    _onClosed = null;
    onClosed(reason);
  }
}
