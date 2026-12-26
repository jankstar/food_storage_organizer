import 'dart:async';

import 'package:flutter/foundation.dart';

import '../discovery/discovery_service.dart';
import '../discovery/service_txt.dart';
import '../signaling/connection.dart';
import '../signaling/framing.dart';
import 'pairing_guest.dart';
import 'pairing_messages.dart';

/// Why joining failed (B-57).
enum JoinFailure {
  invalid,
  expired,
  used,
  declined,
  notFound,

  /// The other device speaks another protocol version (S-17).
  incompatible,

  /// The copy of the database could not be made (A-15).
  backup,
  notSaved,
}

/// Looks for the inviting device, sends the request and waits for the answer,
/// again and again if the connection breaks (S-03, S-05).
class PairingJoiner extends ChangeNotifier {
  PairingJoiner({
    required this._guest,
    required this._service,
    required this._dial,
    required this._onAccepted,
    required this._onFailed,
  });

  /// Time without any connection to the other device until it counts as not
  /// found.
  static const searchTimeout = Duration(seconds: 60);
  static const dialTimeout = Duration(seconds: 3);
  static const retryDelay = Duration(seconds: 2);

  final PairingGuest _guest;
  final DiscoveryService _service;
  final Dial _dial;

  /// One of the two is called once, unless [dispose] comes first.
  final void Function(PairAccept accept) _onAccepted;
  final void Function(JoinFailure failure) _onFailed;

  bool _isRunning = false;
  bool _isOver = false;
  bool _isAsking = false;
  bool _isAttempting = false;
  Timer? _timeout;
  Timer? _retry;
  ServiceSeen? _target;
  PendingConnection? _pending;
  ByteConnection? _connection;
  Future<void> _queue = Future.value();

  /// Whether the other device has the request, so that its user has to decide.
  bool get isAsking => _isAsking;

  /// Starts, or goes on after [pause].
  void resume() {
    if (_isRunning || _isOver) return;
    _isRunning = true;
    _watchTimeout();
    _enqueue(() async {
      if (!_isRunning) return;
      try {
        // Only searches, without announcing this device (S-49).
        await _service.start(own: null, port: 0, onEvent: _onEvent);
      } catch (_) {
        // The timeout ends the attempt.
      }
    });
  }

  /// Stops while the app is in the background (S-34).
  void pause() {
    if (!_isRunning) return;
    _isRunning = false;
    _timeout?.cancel();
    _retry?.cancel();
    _retry = null;
    _target = null;
    _pending?.cancel();
    _pending = null;
    _connection?.abort();
    _connection = null;
    _enqueue(_service.stop);
  }

  /// Completes once the search has ended, so that another one may start.
  Future<void> close() {
    _isOver = true;
    pause();
    return _queue;
  }

  @override
  void dispose() {
    unawaited(close());
    super.dispose();
  }

  void _enqueue(Future<void> Function() operation) =>
      _queue = _queue.then((_) => operation().catchError((Object _) {}));

  void _onEvent(DiscoveryEvent event) {
    if (!_isRunning) return;
    switch (event) {
      case ServiceSeen():
        final txt = ServiceTxt.tryParse(event.attributes);
        final invitation = _guest.invitation;
        if (txt == null ||
            txt.deviceId != invitation.deviceId ||
            txt.householdHash != householdHashOf(invitation.householdId)) {
          return;
        }
        if (txt.version != protocolVersion) {
          return _fail(JoinFailure.incompatible);
        }
        if (event.addresses.isEmpty || event.port <= 0) return;
        _target = event;
        unawaited(_attempt());
      case ServiceLost(:final name):
        if (_target?.name == name) _target = null;
      case SearchStarted() || SearchFailed() || DiscoveryNotice():
        break;
    }
  }

  Future<void> _attempt() async {
    final target = _target;
    if (target == null || _isAttempting || !_isRunning) return;
    _isAttempting = true;
    _retry?.cancel();
    _retry = null;
    try {
      for (final address in dialOrder(target.addresses)) {
        final connection = await _connect(address, target.port);
        if (!_isRunning) {
          connection?.abort();
          return;
        }
        if (connection == null) continue;
        _connection = connection;
        await _ask(connection);
        connection.abort();
        _connection = null;
        break;
      }
    } finally {
      _isAttempting = false;
      if (_isRunning) {
        if (_isAsking) {
          _isAsking = false;
          _watchTimeout();
          notifyListeners();
        }
        _retry = Timer(retryDelay, () {
          unawaited(
            _service.resolveAgain(target.name).catchError((Object _) {}),
          );
          unawaited(_attempt());
        });
      }
    }
  }

  Future<ByteConnection?> _connect(String address, int port) async {
    final pending = _pending = _dial(address, port);
    try {
      return await pending.connection.timeout(dialTimeout);
    } catch (_) {
      pending.cancel();
      return null;
    }
  }

  /// Sends the request and waits for an answer. Returns when the connection
  /// ends or brings anything else.
  Future<void> _ask(ByteConnection connection) async {
    connection.send(encodeFrame(await _guest.request()));
    if (!_isRunning) return;
    _timeout?.cancel();
    _isAsking = true;
    notifyListeners();
    final decoder = FrameDecoder();
    try {
      await for (final Uint8List chunk in connection.input) {
        for (final payload in decoder.add(chunk)) {
          final step = await _guest.receive(payload);
          if (!_isRunning) return;
          switch (step) {
            case GuestAccepted(:final accept):
              _finish();
              _onAccepted(accept);
            case GuestRejected(:final reason):
              _fail(switch (reason) {
                PairRejectReason.expired => JoinFailure.expired,
                PairRejectReason.used => JoinFailure.used,
                PairRejectReason.declined => JoinFailure.declined,
              });
            case GuestRefused():
              _fail(JoinFailure.invalid);
            case GuestIgnored():
              break;
          }
          return;
        }
      }
    } catch (_) {
      // Network error or bad length: the next attempt may work.
    }
  }

  void _watchTimeout() {
    _timeout?.cancel();
    _timeout = Timer(searchTimeout, () => _fail(JoinFailure.notFound));
  }

  void _finish() {
    _isOver = true;
    pause();
  }

  void _fail(JoinFailure failure) {
    if (_isOver) return;
    _finish();
    _onFailed(failure);
  }
}
