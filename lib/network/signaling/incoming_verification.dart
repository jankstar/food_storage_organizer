import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'connection.dart';
import 'framing.dart';
import 'handshake_result.dart';
import 'signaling_channel.dart';
import 'signed_text.dart';
import 'verification.dart';

/// An incoming connection while an invitation is known: it begins with either
/// `hello` or `pair_request` (S-35). The first message decides who goes on
/// with it. Until then it counts as unverified.
class IncomingVerification implements Verification {
  IncomingVerification(
    ByteConnection connection, {
    required this._check,
    required this._pair,
  }) : _connection = _Replayed(connection) {
    _timer = Timer(
      verificationTimeout,
      () => _abort(const Unfinished('Zeitüberschreitung')),
    );
    unawaited(_connection.firstFrame.then(_onFirst));
  }

  final Verification Function(ByteConnection connection) _check;
  final void Function(ByteConnection connection) _pair;
  final _Replayed _connection;
  final Completer<HandshakeResult> _result = Completer();
  late final Timer _timer;
  Verification? _verification;

  void _onFirst(Uint8List? payload) {
    if (_result.isCompleted) return;
    _timer.cancel();
    if (payload == null) {
      return _abort(const Unfinished('Verbindung getrennt'));
    }
    if (_isPairRequest(payload)) {
      _result.complete(const Unfinished('Kopplungsanfrage'));
      _pair(_connection);
      return;
    }
    final verification = _verification = _check(_connection);
    unawaited(verification.result.then(_result.complete));
  }

  static bool _isPairRequest(Uint8List payload) {
    try {
      return decodeJsonObject(utf8.decode(payload))?['type'] == 'pair_request';
    } on FormatException {
      return false;
    }
  }

  void _abort(HandshakeResult reason) {
    _connection.abort();
    _result.complete(reason);
  }

  @override
  Future<HandshakeResult> get result => _result.future;

  @override
  SignalingChannel get channel => _verification!.channel;

  @override
  void cancel() {
    if (_verification case final verification?) return verification.cancel();
    _timer.cancel();
    if (!_result.isCompleted) _abort(const Unfinished('abgebrochen'));
  }
}

/// A connection whose first message was read ahead. [input] delivers all bytes
/// from the beginning.
class _Replayed implements ByteConnection {
  _Replayed(this._inner) {
    _subscription = _inner.input.listen(
      (chunk) {
        _input.add(chunk);
        _readAhead(chunk);
      },
      onError: (Object error) {
        _input.addError(error);
        _finishFirst(null);
      },
      onDone: () {
        _finishFirst(null);
        unawaited(_input.close());
      },
    );
    _input
      ..onPause = _subscription.pause
      ..onResume = _subscription.resume;
  }

  final ByteConnection _inner;
  final FrameDecoder _decoder = FrameDecoder();
  final Completer<Uint8List?> _first = Completer();
  final StreamController<Uint8List> _input = StreamController();
  late final StreamSubscription<Uint8List> _subscription;

  /// Null if the connection ends before.
  Future<Uint8List?> get firstFrame => _first.future;

  void _readAhead(Uint8List chunk) {
    if (_first.isCompleted) return;
    try {
      final frames = _decoder.add(chunk).iterator;
      if (frames.moveNext()) _finishFirst(frames.current);
    } on FrameException {
      _finishFirst(null);
    }
  }

  void _finishFirst(Uint8List? payload) {
    if (!_first.isCompleted) _first.complete(payload);
  }

  @override
  String get remoteAddress => _inner.remoteAddress;

  @override
  Stream<Uint8List> get input => _input.stream;

  @override
  void send(List<int> bytes) => _inner.send(bytes);

  @override
  Future<void> finish() => _inner.finish();

  @override
  void abort() => _inner.abort();
}
