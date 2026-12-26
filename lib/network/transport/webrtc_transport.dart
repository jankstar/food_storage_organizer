import 'dart:async';

import '../../core/time_format.dart';
import '../log_texts.dart';
import '../signaling/handshake_result.dart';
import '../signaling/signaling_channel.dart';
import '../signaling/signaling_message.dart';
import 'peer_session.dart';
import 'rtc_connection.dart';
import 'sync_transport.dart';

/// What the transport reports to whoever makes the connections.
class TransportEvents {
  const TransportEvents({
    required this.onOpened,
    required this.onSetupFailed,
    required this.onEnded,
    required this.onRejected,
  });

  final void Function(DeviceId device) onOpened;

  /// No connection came about, and no other one is being set up.
  final void Function(DeviceId device) onSetupFailed;

  /// A connection that was in use ended, or the other side ended the setup on
  /// purpose.
  final void Function(DeviceId device, DisconnectReason reason) onEnded;

  final void Function(DeviceId device, RejectReason reason) onRejected;
}

class _Device {
  _Device(this.label);

  String label;

  /// The one connection of this pair, being set up or in use (S-39).
  PeerSession? current;
  DateTime? startedAt;
  DateTime? openedAt;

  /// Trusted connections on which no offer has arrived yet.
  final Set<PeerSession> waiting = {};
  PeerState? state;

  bool get isIdle => current == null && waiting.isEmpty;
}

/// [SyncTransport] over WebRTC. Gets trusted connections with [attach] and
/// makes sure that there is at most one per device (S-39).
class WebRtcTransport implements SyncTransport {
  WebRtcTransport({
    required this.ownDeviceId,
    required this._createRtc,
    required this._events,
    required this._log,
    required this._now,
  });

  final DeviceId ownDeviceId;
  final CreateRtcConnection _createRtc;
  final TransportEvents _events;
  final void Function(String message) _log;
  final DateTime Function() _now;

  final Map<DeviceId, _Device> _devices = {};
  final StreamController<PeerState> _peers = StreamController.broadcast();
  final StreamController<PeerMessage> _messages = StreamController.broadcast();
  bool _isActive = false;

  /// Longest time [stop] waits for the native side.
  static const _stopTimeout = Duration(seconds: 2);

  @override
  Stream<PeerState> get peers => _peers.stream;

  @override
  Stream<PeerMessage> get messages => _messages.stream;

  /// Null if there was no connection to the device yet.
  PeerState? stateOf(DeviceId device) => _devices[device]?.state;

  bool isConnected(DeviceId device) => stateOf(device) is PeerConnected;

  /// Whether a connection is being set up or in use.
  bool isBusy(DeviceId device) => !(_devices[device]?.isIdle ?? true);

  @override
  Future<void> start() async => _isActive = true;

  /// Everything visible happens at once; the future waits for the release.
  @override
  Future<void> stop() async {
    _isActive = false;
    final devices = _devices.values.toList();
    _devices.clear();
    final closing = [
      for (final device in devices) ...[
        ?device.current?.close(bye: ByeReason.paused),
        for (final session in device.waiting)
          session.close(bye: ByeReason.paused),
      ],
    ];
    await Future.wait(closing).timeout(_stopTimeout, onTimeout: () => const []);
  }

  /// Closes the streams for good.
  Future<void> dispose() async {
    await stop();
    await _peers.close();
    await _messages.close();
  }

  @override
  Future<void> send(DeviceId peer, List<int> message) async {
    final session = _devices[peer]?.current;
    if (session == null) throw StateError('Not connected');
    await session.send(message);
  }

  /// Sets up a WebRTC connection over a trusted [channel].
  void attach(
    DeviceId deviceId,
    SignalingChannel channel, {
    required String label,
    required bool isOutgoing,
  }) {
    if (!_isActive) {
      channel.abort();
      return;
    }
    final device = (_devices[deviceId] ??= _Device(label))..label = label;
    final isOfferer = ownDeviceId.compareTo(deviceId) < 0;
    final current = device.current;
    // The other side connects again although this connection seems to be in
    // use, so it has lost it (S-39).
    final isLostByPeer = !isOutgoing && (current?.isQuiet ?? false);
    if (isOfferer && current != null && !isLostByPeer) {
      unawaited(channel.finish());
      _log('$label: weitere Verbindung geschlossen');
      return;
    }
    final session = PeerSession(
      isOfferer: isOfferer,
      channel: channel,
      createRtc: _createRtc,
      onOffer: (session) => _use(deviceId, device, session),
      onOpen: (session) => _onOpen(deviceId, device),
      onMessage: (session, bytes) {
        if (identical(device.current, session)) {
          _messages.add(PeerMessage(deviceId, bytes));
        }
      },
      // Only a connection of our own may exclude a device (S-29).
      onEnd: (session, reason, rejection) => _onEnd(
        deviceId,
        device,
        session,
        reason,
        isOutgoing ? rejection : null,
      ),
      onNotice: (message) => _log('${device.label}: $message'),
    );
    if (isOfferer) {
      _use(deviceId, device, session);
    } else {
      device.waiting.add(session);
    }
    session.start();
  }

  /// Disconnects because the user wants it (S-38).
  void disconnect(DeviceId deviceId) {
    final device = _devices[deviceId];
    if (device == null || device.isIdle) return;
    final current = device.current;
    final waiting = device.waiting.toList();
    device.current = null;
    device.waiting.clear();
    if (current != null) unawaited(current.close(bye: ByeReason.user));
    for (final session in waiting) {
      unawaited(session.close(bye: ByeReason.user));
    }
    _logEnd(device, DisconnectReason.user);
    _setState(device, PeerDisconnected(deviceId, DisconnectReason.user));
  }

  /// Forgets how the last connection to a device ended.
  void clearResult(DeviceId deviceId) {
    if (_devices[deviceId]?.isIdle ?? false) _devices.remove(deviceId);
  }

  /// Makes [session] the connection of the pair and replaces the previous one.
  void _use(DeviceId deviceId, _Device device, PeerSession session) {
    device.waiting.remove(session);
    final previous = device.current;
    device
      ..current = session
      ..startedAt = _now()
      ..openedAt = null;
    if (previous != null) {
      unawaited(previous.close());
      _log('${device.label}: Verbindung wird ersetzt');
    }
    _log('${device.label}: Verbindung wird aufgebaut');
    _setState(device, PeerConnecting(deviceId));
  }

  void _onOpen(DeviceId deviceId, _Device device) {
    final now = device.openedAt = _now();
    _log(
      '${device.label}: verbunden nach '
      '${formatDuration(now.difference(device.startedAt!))}',
    );
    _setState(device, PeerConnected(deviceId, now));
    _events.onOpened(deviceId);
  }

  void _onEnd(
    DeviceId deviceId,
    _Device device,
    PeerSession session,
    DisconnectReason reason,
    RejectReason? rejection,
  ) {
    if (identical(device.current, session)) {
      final wasOpen = device.openedAt != null;
      _logEnd(device, reason);
      device.current = null;
      _setState(device, PeerDisconnected(deviceId, reason));
      _report(deviceId, device, reason, rejection, wasOpen: wasOpen);
      return;
    }
    device.waiting.remove(session);
    // The other side closes connections it does not need. That is no failure
    // as long as there is another one.
    if (!device.isIdle) return;
    _logEnd(device, reason);
    _setState(device, PeerDisconnected(deviceId, reason));
    _report(deviceId, device, reason, rejection, wasOpen: false);
  }

  void _report(
    DeviceId deviceId,
    _Device device,
    DisconnectReason reason,
    RejectReason? rejection, {
    required bool wasOpen,
  }) {
    final isOnPurpose =
        reason == DisconnectReason.peer || reason == DisconnectReason.paused;
    if (rejection != null) {
      _events.onRejected(deviceId, rejection);
    } else if (wasOpen || isOnPurpose) {
      _events.onEnded(deviceId, reason);
    } else if (device.isIdle) {
      _events.onSetupFailed(deviceId);
    }
  }

  void _logEnd(_Device device, DisconnectReason reason) {
    final openedAt = device.openedAt;
    final duration = openedAt == null
        ? ''
        : ' nach ${formatDuration(_now().difference(openedAt))}';
    device.openedAt = null;
    _log('${device.label}: getrennt$duration, ${reason.logText}');
  }

  void _setState(_Device device, PeerState state) {
    device.state = state;
    _peers.add(state);
  }
}
