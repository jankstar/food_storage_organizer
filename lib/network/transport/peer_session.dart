import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../signaling/handshake_result.dart';
import '../signaling/signaling_channel.dart';
import '../signaling/signaling_message.dart';
import '../signaling/signed_text.dart';
import 'rtc_connection.dart';
import 'sync_transport.dart';

/// Sets up one WebRTC connection over a trusted signaling channel and keeps it
/// alive until it ends. Never reused.
class PeerSession {
  PeerSession({
    required this.isOfferer,
    required this._channel,
    required this._createRtc,
    required this._onOffer,
    required this._onOpen,
    required this._onMessage,
    required this._onEnd,
    required this._onNotice,
  });

  /// Longest time from the check to the open data channel (S-45).
  static const setupTimeout = Duration(seconds: 15);

  /// Without anything sent for this long, a `ping` follows (S-52).
  static const pingInterval = Duration(seconds: 10);

  /// Without anything received for this long, the connection is over (S-52).
  static const silenceTimeout = Duration(seconds: 30);

  /// After this long without a message, a new connection from the other side
  /// means that it has lost this one (S-39).
  static const quietTime = Duration(seconds: 3);

  /// Longest time `bye` may hold up closing. It needs no answer.
  static const byeTimeout = Duration(milliseconds: 500);

  /// Time for `bye` to leave the device before the connection is released.
  /// The native side reports a message as sent once it is queued.
  static const byeGrace = Duration(milliseconds: 100);

  /// Whether this side has the smaller device id and sends the offer (S-24).
  final bool isOfferer;

  final SignalingChannel _channel;
  final CreateRtcConnection _createRtc;

  /// A verified offer arrived. Not called on the offering side.
  final void Function(PeerSession session) _onOffer;
  final void Function(PeerSession session) _onOpen;
  final void Function(PeerSession session, Uint8List bytes) _onMessage;

  /// The session ended by itself. [rejection] is set if the other side was
  /// refused or refused this device. Not called after [close].
  final void Function(
    PeerSession session,
    DisconnectReason reason,
    RejectReason? rejection,
  )
  _onEnd;
  final void Function(String message) _onNotice;

  RtcConnection? _rtc;
  Future<void> _queue = Future.value();
  Timer? _setupTimer;
  Timer? _pingTimer;
  Timer? _silenceTimer;
  Timer? _quietTimer;

  bool _hasOffer = false;
  bool _hasRemoteDescription = false;
  bool _isDescriptionSent = false;
  bool _isRemoteDone = false;
  bool _isOpen = false;
  bool _isEnded = false;

  /// Received before the description of the other side was set (S-25).
  final List<Candidate> _remoteCandidates = [];

  /// Found before the own description was sent.
  final List<Candidate> _localCandidates = [];

  bool get isOpen => _isOpen && !_isEnded;

  /// Open, but nothing arrived for [quietTime].
  bool get isQuiet => isOpen && !(_quietTimer?.isActive ?? false);

  void start() {
    _setupTimer = Timer(setupTimeout, _onSetupTimeout);
    _channel.listen(
      onMessage: (message) => _enqueue(() => _onSignal(message)),
      // Behind the messages that arrived earlier.
      onClosed: (reason) => _enqueue(() async => _onSignalingClosed(reason)),
    );
    if (isOfferer) _enqueue(_offer);
  }

  /// Sends a message of at most [maxMessageLength] bytes.
  Future<void> send(List<int> bytes) async {
    if (!isOpen) throw StateError('Not connected');
    if (bytes.length > maxMessageLength) {
      throw ArgumentError.value(bytes.length, 'bytes', 'Too long');
    }
    _restartPingTimer();
    try {
      await _rtc!.send(Uint8List.fromList(bytes));
    } catch (_) {
      _end(DisconnectReason.lost);
      rethrow;
    }
  }

  /// Ends the session on purpose. With [bye], the other side is told first, on
  /// every way that is still open. Everything visible happens at once, only the release takes time.
  Future<void> close({ByeReason? bye}) async {
    if (_isEnded) return;
    final sendBye = bye != null && _isOpen;
    _stop();
    final rtc = _rtc;
    _rtc = null;
    if (bye == null) {
      _channel.abort();
    } else {
      _channel.send(Bye(bye));
    }
    await Future.wait([
      if (bye != null) _channel.finish(),
      if (rtc != null) _closeRtc(rtc, sendBye ? bye : null),
    ]);
  }

  static Future<void> _closeRtc(RtcConnection rtc, ByeReason? bye) async {
    if (bye != null) {
      try {
        await rtc
            .send(_encode({'type': 'bye', 'reason': bye.name}))
            .timeout(byeTimeout);
        await Future<void>.delayed(byeGrace);
      } catch (_) {
        // The other side then notices by itself (S-52).
      }
    }
    await _release(rtc);
  }

  void _enqueue(Future<void> Function() operation) {
    _queue = _queue.then((_) async {
      if (_isEnded) return;
      try {
        await operation();
      } catch (_) {
        // The error text may contain descriptions and must not be logged.
        _end(DisconnectReason.setup);
      }
    });
  }

  Future<void> _offer() async {
    final rtc = await _openRtc();
    if (rtc == null) return;
    final sdp = await rtc.createOffer();
    _sendDescription(Offer(sdp));
  }

  Future<void> _onSignal(SignalingMessage message) async {
    switch (message) {
      case Offer(:final sdp) when !isOfferer && !_hasOffer:
        _hasOffer = true;
        _onOffer(this);
        final rtc = await _openRtc();
        if (rtc == null) return;
        final answer = await rtc.acceptOffer(sdp);
        _sendDescription(Answer(answer));
        await _useRemoteCandidates(rtc);
      case Answer(:final sdp)
          when isOfferer && _isDescriptionSent && !_hasRemoteDescription:
        final rtc = _rtc!;
        await rtc.acceptAnswer(sdp);
        await _useRemoteCandidates(rtc);
      case Candidate():
        final rtc = _rtc;
        if (rtc == null || !_hasRemoteDescription) {
          _remoteCandidates.add(message);
        } else {
          await _addCandidate(rtc, message);
        }
      case Done():
        _isRemoteDone = true;
        _finishSignaling();
      case Bye(:final reason):
        _end(switch (reason) {
          ByeReason.user => DisconnectReason.peer,
          ByeReason.paused => DisconnectReason.paused,
        });
      case Offer() || Answer():
        _onNotice('unerwartete Nachricht im Aufbau');
        _end(DisconnectReason.setup);
    }
  }

  /// Creates the native connection. Returns null if the session ended in the
  /// meantime; then the connection is released again.
  Future<RtcConnection?> _openRtc() async {
    final rtc = await _createRtc(
      RtcEvents(
        onCandidate: _onLocalCandidate,
        onOpen: _onChannelOpen,
        onMessage: _onData,
        onClosed: () =>
            _end(_isOpen ? DisconnectReason.lost : DisconnectReason.setup),
      ),
    );
    if (_isEnded) {
      await _release(rtc);
      return null;
    }
    return _rtc = rtc;
  }

  void _sendDescription(SignalingMessage description) {
    if (_isEnded) return;
    _channel.send(description);
    _isDescriptionSent = true;
    _localCandidates
      ..forEach(_channel.send)
      ..clear();
  }

  void _onLocalCandidate(Candidate candidate) {
    if (_isEnded) return;
    if (_isDescriptionSent) {
      _channel.send(candidate);
    } else {
      _localCandidates.add(candidate);
    }
  }

  Future<void> _useRemoteCandidates(RtcConnection rtc) async {
    _hasRemoteDescription = true;
    final candidates = _remoteCandidates.toList();
    _remoteCandidates.clear();
    for (final candidate in candidates) {
      await _addCandidate(rtc, candidate);
    }
  }

  Future<void> _addCandidate(RtcConnection rtc, Candidate candidate) async {
    if (_isEnded) return;
    try {
      await rtc.addCandidate(candidate);
    } catch (_) {
      // Others may still work.
      if (!_isEnded) _onNotice('eine Adresse war nicht verwendbar');
    }
  }

  void _onChannelOpen() {
    if (_isEnded || _isOpen) return;
    _isOpen = true;
    _channel.send(const Done());
    _finishSignaling();
    _restartPingTimer();
    _restartSilenceTimer();
    _onOpen(this);
  }

  /// Closes the TCP connection once both sides are done (S-45).
  void _finishSignaling() {
    if (!_isOpen || !_isRemoteDone) return;
    _setupTimer?.cancel();
    unawaited(_channel.finish());
  }

  void _onSignalingClosed(HandshakeResult reason) {
    if (reason case Rejected(reason: final rejection)) {
      _end(
        _isOpen ? DisconnectReason.lost : DisconnectReason.setup,
        rejection: rejection,
      );
    } else if (!_isOpen) {
      _end(DisconnectReason.setup);
    }
  }

  void _onSetupTimeout() {
    if (_isOpen) {
      // Only the `done` of the other side is missing.
      unawaited(_channel.finish());
    } else {
      _end(DisconnectReason.setup);
    }
  }

  void _onData(Uint8List? bytes) {
    if (_isEnded) return;
    _onChannelOpen();
    _restartSilenceTimer();
    if (bytes == null || bytes.length > maxMessageLength) {
      _onNotice('unlesbare oder zu lange Nachricht ignoriert');
      return;
    }
    final Map<String, Object?>? message;
    try {
      message = decodeJsonObject(utf8.decode(bytes));
    } on FormatException {
      _onNotice('fehlerhafte Nachricht ignoriert');
      return;
    }
    switch (message?['type']) {
      case 'ping':
        break;
      case 'bye':
        _end(switch (message?['reason']) {
          'user' => DisconnectReason.peer,
          'paused' => DisconnectReason.paused,
          _ => DisconnectReason.lost,
        });
      case String():
        _onMessage(this, bytes);
      default:
        _onNotice('fehlerhafte Nachricht ignoriert');
    }
  }

  void _restartPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = Timer(pingInterval, () {
      // A failure ends the session, there is nothing else to do.
      send(_encode({'type': 'ping'})).ignore();
    });
  }

  void _restartSilenceTimer() {
    _silenceTimer?.cancel();
    _silenceTimer = Timer(silenceTimeout, () => _end(DisconnectReason.silence));
    _quietTimer?.cancel();
    _quietTimer = Timer(quietTime, () {});
  }

  void _stop() {
    _isEnded = true;
    _setupTimer?.cancel();
    _pingTimer?.cancel();
    _silenceTimer?.cancel();
    _quietTimer?.cancel();
    _remoteCandidates.clear();
    _localCandidates.clear();
  }

  void _end(DisconnectReason reason, {RejectReason? rejection}) {
    if (_isEnded) return;
    _stop();
    unawaited(_channel.finish());
    final rtc = _rtc;
    _rtc = null;
    if (rtc != null) unawaited(_release(rtc));
    _onEnd(this, reason, rejection);
  }

  static Future<void> _release(RtcConnection rtc) async {
    try {
      await rtc.close();
    } catch (_) {
      // Nothing more can be done about it.
    }
  }

  static Uint8List _encode(Map<String, Object?> message) =>
      utf8.encode(jsonEncode(message));
}
