import 'dart:async';

import 'package:flutter/foundation.dart';

import '../log_texts.dart';
import '../signaling/connect_policy.dart';
import '../signaling/connection.dart';
import '../signaling/peer_connector.dart';
import '../signaling/signaling_channel.dart';
import '../signaling/signaling_message.dart';
import '../signaling/tcp_listener.dart';
import '../signaling/verification.dart';
import '../transport/rtc_connection.dart';
import '../transport/sync_transport.dart';
import '../transport/test_messages.dart';
import '../transport/webrtc_transport.dart';
import 'discovery_service.dart';
import 'event_log.dart';
import 'local_network.dart';
import 'peer.dart';
import 'peer_registry.dart';
import 'service_txt.dart';

enum SearchState { stopped, starting, running, failed }

/// Runs port, announcement, search and connections, and exposes their state.
///
/// Starting and stopping are queued, so fast lifecycle changes never leave two
/// services behind (S-34).
class DiscoveryController extends ChangeNotifier {
  DiscoveryController({
    required this.own,
    required this._service,
    required this._portListener,
    required Dial dial,
    required Verify verify,
    required CreateRtcConnection createRtc,
    required this._hasLocalNetwork,
    ConnectMode connectMode = ConnectMode.automatic,
    ConnectTrigger? trigger,
    DateTime Function() now = DateTime.now,
  }) : _policy = ConnectPolicy(connectMode),
       _log = EventLog(now: now),
       _registry = PeerRegistry(
         ownDeviceId: own.deviceId,
         householdHash: own.householdHash,
         now: now,
       ) {
    _trigger = trigger ?? _policy.trigger;
    _transport = WebRtcTransport(
      ownDeviceId: own.deviceId,
      createRtc: createRtc,
      events: TransportEvents(
        onOpened: _onOpened,
        onSetupFailed: _onSetupFailed,
        onEnded: _onEnded,
        onRejected: (deviceId, reason) => _connector.reject(deviceId, reason),
      ),
      log: _logAndNotify,
      now: now,
    );
    _transportChanges = _transport.peers.listen((_) => _notify());
    _testMessages = TestMessages(
      transport: _transport,
      log: (deviceId, message) =>
          _logAndNotify('${_labelOf(deviceId)}: $message'),
      onChanged: _notify,
    );
    _connector = PeerConnector(
      ownDeviceId: own.deviceId,
      dial: dial,
      verify: verify,
      isBusy: _transport.isBusy,
      onTrusted: _onTrusted,
      resolveAgain: _resolveAgain,
      log: _logAndNotify,
      onChanged: _notify,
    );
  }

  /// Time the search has to find the own service (S-15).
  static const ownServiceTimeout = Duration(seconds: 5);

  /// Time between two looks at the network interfaces.
  static const networkCheckInterval = Duration(seconds: 3);

  final ServiceTxt own;
  final DiscoveryService _service;
  final PortListener _portListener;
  final HasLocalNetwork _hasLocalNetwork;
  final PeerRegistry _registry;
  final EventLog _log;
  final ConnectPolicy _policy;
  late final ConnectTrigger _trigger;
  late final PeerConnector _connector;
  late final WebRtcTransport _transport;
  late final StreamSubscription<PeerState> _transportChanges;
  late final TestMessages _testMessages;

  /// Peers that are online and were passed to [_trigger].
  final Set<String> _triggered = {};

  /// Online peers that said they are paused. They count as new once the search
  /// reports them again (S-53).
  final Set<String> _paused = {};

  Future<void> _queue = Future.value();
  bool _isActive = false;
  bool _isDisposed = false;

  /// Increases with every resume and pause. Work and events that belong to an
  /// older session are dropped.
  int _session = 0;

  Timer? _ownServiceTimer;
  Timer? _networkTimer;
  SearchState _searchState = SearchState.stopped;
  int? _port;
  bool _isNetworkUnavailable = false;
  bool _isWithoutNetwork = false;

  SearchState get searchState => _searchState;
  int? get port => _port;

  /// Whether the search does not even find this device, most likely because
  /// access to the local network was denied (S-15).
  bool get isNetworkUnavailable => _isNetworkUnavailable;

  /// Whether this device is not connected to any local network.
  bool get isWithoutNetwork => _isWithoutNetwork;
  List<Peer> get peers => _registry.peers;
  List<LogEntry> get logEntries => _log.entries;
  String get logText => _log.toText();
  LinkState linkOf(String deviceId) => _connector.stateOf(deviceId);

  /// Whether a visible peer could not be reached three times in a row.
  bool get hasUnreachablePeer => _connector.hasUnreachable;

  void retryUnreachable() =>
      _connector.retryUnreachable(isUnlimited: _isAutomatic);

  bool get _isAutomatic => _policy.mode == ConnectMode.automatic;

  ConnectMode get connectMode => _policy.mode;

  /// Changes when this device connects on its own (S-36). Existing connections
  /// stay.
  set connectMode(ConnectMode mode) {
    if (mode == _policy.mode) return;
    final blocked = {
      for (final peer in _registry.peers)
        if (_policy.isBlocked(peer.deviceId)) peer.deviceId,
    };
    _policy.mode = mode;
    _log.add('Verbindung: ${mode.logText}');
    if (_isAutomatic) {
      for (final peer in _registry.peers) {
        if (peer.status != PeerStatus.online ||
            _paused.contains(peer.deviceId)) {
          continue;
        }
        if (blocked.contains(peer.deviceId)) {
          // The user lifts "Trennen" (S-38). The other side would refuse a
          // connection that counts as automatic (S-47).
          _connector.connectNow(peer.deviceId, isUnlimited: true);
        } else {
          _triggerConnect(peer);
        }
      }
    } else {
      _connector.cancelAutomatic();
    }
    _notify();
  }

  /// Current connection to a device, or how the last one ended. Null if there
  /// was none since the device appeared.
  PeerState? connectionOf(String deviceId) => _transport.stateOf(deviceId);

  /// Whether a connection is being set up or the user is waiting for one.
  bool isConnecting(String deviceId) =>
      _transport.stateOf(deviceId) is PeerConnecting ||
      _connector.isConnectingForUser(deviceId);

  TestRecord? testRecordOf(String deviceId) => _testMessages.recordOf(deviceId);

  Future<void> sendTestText(String deviceId, String text) =>
      _testMessages.sendText(deviceId, text);

  Future<void> sendLargeTest(String deviceId) =>
      _testMessages.sendLarge(deviceId);

  /// Connects because the user wants it (S-37).
  void connect(String deviceId) {
    if (_transport.isConnected(deviceId)) return;
    _policy.unblock(deviceId);
    _paused.remove(deviceId);
    _log.add('${_labelOf(deviceId)}: Verbinden gewählt');
    _connector.connectNow(deviceId, isUnlimited: _isAutomatic);
    _notify();
  }

  /// Disconnects because the user wants it. Neither side connects again on its
  /// own (S-38).
  void disconnect(String deviceId) {
    _policy.block(deviceId);
    _log.add('${_labelOf(deviceId)}: Trennen gewählt');
    _connector.cancel(deviceId);
    _transport.disconnect(deviceId);
    _notify();
  }

  /// Starts everything. Does nothing if already active.
  void resume() {
    if (_isActive || _isDisposed) return;
    _isActive = true;
    final session = ++_session;
    _connector.start();
    unawaited(_transport.start());
    _searchState = SearchState.starting;
    _log.add('Suche wird gestartet');
    _enqueue(() => _open(session));
    unawaited(_checkNetwork(session));
    _networkTimer = Timer.periodic(
      networkCheckInterval,
      (_) => unawaited(_checkNetwork(session)),
    );
    notifyListeners();
  }

  /// Stops everything and marks all peers as offline.
  void pause() {
    if (!_isActive) return;
    _isActive = false;
    _session++;
    _connector.stop();
    // Says goodbye before the announcement ends. Waits for no answer (S-34).
    final stopping = _transport.stop();
    _triggered.clear();
    _paused.clear();
    _ownServiceTimer?.cancel();
    _ownServiceTimer = null;
    _networkTimer?.cancel();
    _networkTimer = null;
    _isNetworkUnavailable = false;
    _isWithoutNetwork = false;
    _searchState = SearchState.stopped;
    _port = null;
    _registry.markAllOffline();
    _log.add('Suche beendet');
    _enqueue(_close);
    _enqueue(() => stopping);
    notifyListeners();
  }

  void removeOfflinePeers() {
    // A connected device stays, even if the search lost it (S-46).
    _registry.removeOffline(keep: _transport.isBusy);
    notifyListeners();
  }

  @override
  void dispose() {
    pause();
    _isDisposed = true;
    unawaited(_transportChanges.cancel());
    _testMessages.dispose();
    unawaited(_transport.dispose());
    super.dispose();
  }

  void _enqueue(Future<void> Function() operation) =>
      _queue = _queue.then((_) => operation());

  Future<void> _open(int session) async {
    if (session != _session) return;
    _watchOwnService();
    try {
      final port = await _portListener.open(
        onConnection: (connection) {
          if (session == _session) {
            _connector.accept(connection);
          } else {
            connection.abort();
          }
        },
        onNotice: (message) {
          if (session == _session) _logAndNotify(message);
        },
      );
      // Paused in the meantime: the queued close cleans up.
      if (session != _session) return;
      _port = port;
      _logAndNotify('TCP-Port $port geöffnet');
      await _service.start(
        own: own,
        port: port,
        onEvent: (event) {
          if (session == _session) _onEvent(event);
        },
      );
    } catch (error) {
      if (session == _session) {
        _port = null;
        _searchState = SearchState.failed;
        _logAndNotify('Start fehlgeschlagen: $error');
      }
      await _close();
    }
  }

  Future<void> _close() async {
    // Each step runs even if the other one fails.
    for (final step in [_service.stop, _portListener.close]) {
      try {
        await step();
      } catch (error) {
        _logAndNotify('Beenden fehlgeschlagen: $error');
      }
    }
  }

  void _onEvent(DiscoveryEvent event) {
    switch (event) {
      case SearchStarted():
        _searchState = SearchState.running;
        _log.add('Suche läuft');
      case SearchFailed(:final message):
        _searchState = SearchState.failed;
        _registry.markAllOffline();
        _log.add('Suche abgebrochen: $message');
      case ServiceSeen():
        _onServiceSeen(event);
      case ServiceLost(:final name):
        final peer = _registry.serviceLost(name);
        _log.add(
          peer == null
              ? 'Dienst $name verschwunden'
              : '${peer.label} ist offline ($name)',
        );
      case DiscoveryNotice(:final message):
        _log.add(message);
    }
    _updateConnector();
    _watchOwnService();
    notifyListeners();
  }

  /// Passes visible peers on to the connector.
  void _updateConnector() {
    for (final peer in _registry.peers) {
      if (peer.status == PeerStatus.offline || !peer.isCompatible) {
        _triggered.remove(peer.deviceId);
        _paused.remove(peer.deviceId);
        _connector.peerGone(peer.deviceId);
        continue;
      }
      _connector.peerVisible(peer);
      if (peer.status == PeerStatus.online && _triggered.add(peer.deviceId)) {
        // Appeared anew, which also lifts "Trennen" (S-38).
        _policy.unblock(peer.deviceId);
        _transport.clearResult(peer.deviceId);
        _triggerConnect(peer);
      }
    }
  }

  void _triggerConnect(Peer peer, {bool afterLoss = false}) => _trigger(
    peer,
    () => _connector.request(peer.deviceId, afterLoss: afterLoss),
  );

  /// Takes over a checked connection. After "Trennen", only one that the user
  /// of the other device asked for is accepted (S-47).
  void _onTrusted(
    Peer peer,
    SignalingChannel channel, {
    required bool isOutgoing,
    required bool isManual,
  }) {
    if (_policy.isBlocked(peer.deviceId)) {
      if (!isManual) {
        channel.send(const Bye(ByeReason.user));
        unawaited(channel.finish());
        _logAndNotify('${peer.label}: abgelehnt, Verbindung wurde getrennt');
        return;
      }
      _policy.unblock(peer.deviceId);
    }
    _transport.attach(
      peer.deviceId,
      channel,
      label: peer.label,
      isOutgoing: isOutgoing,
    );
  }

  void _onSetupFailed(String deviceId) {
    _connector.setupFailed(deviceId);
    // The attempt may have replaced a connection this device did not miss yet.
    final peer = _registry.peerOf(deviceId);
    if (peer?.status == PeerStatus.online && !_paused.contains(deviceId)) {
      _triggerConnect(peer!, afterLoss: true);
    }
  }

  void _onOpened(String deviceId) {
    // One of the two sides wanted it.
    _policy.unblock(deviceId);
    _paused.remove(deviceId);
    _connector.connected(deviceId);
  }

  /// A connection ended that this device did not end.
  void _onEnded(String deviceId, DisconnectReason reason) {
    _connector.cancel(deviceId);
    if (reason == DisconnectReason.peer) _policy.block(deviceId);
    final peer = _registry.peerOf(deviceId);
    if (peer == null || peer.status != PeerStatus.online) return;
    if (reason == DisconnectReason.paused) {
      _paused.add(deviceId);
    } else {
      _triggerConnect(peer, afterLoss: true);
    }
  }

  String _labelOf(String deviceId) =>
      _registry.peerOf(deviceId)?.label ?? 'Unbekanntes Gerät';

  void _resolveAgain(String deviceId) {
    for (final name in _registry.serviceNamesOf(deviceId)) {
      unawaited(
        _service
            .resolveAgain(name)
            .catchError(
              (Object _) => _logAndNotify('Auflösen von $name fehlgeschlagen'),
            ),
      );
    }
  }

  void _onServiceSeen(ServiceSeen event) {
    final txt = ServiceTxt.tryParse(event.attributes);
    if (txt == null) {
      _log.add('${event.name}: Zusatzdaten fehlen oder sind ungültig');
      return;
    }
    if (_paused.remove(txt.deviceId)) _triggered.remove(txt.deviceId);
    final before = _registry.peerOf(txt.deviceId);
    final sighting = _registry.serviceSeen(
      serviceName: event.name,
      txt: txt,
      addresses: event.addresses,
      port: event.port,
    );
    // Resolving again for a retry usually brings nothing new.
    final after = _registry.peerOf(txt.deviceId);
    if (sighting == Sighting.online &&
        before?.status == PeerStatus.online &&
        before?.port == after?.port &&
        listEquals(before?.addresses, after?.addresses)) {
      return;
    }
    _log.add(switch (sighting) {
      Sighting.ownDevice => 'Eigener Dienst gefunden (${event.name})',
      Sighting.foreignHousehold =>
        '${event.name}: anderer Haushalt, wird ignoriert',
      Sighting.incompatibleVersion =>
        '${event.name}: Protokollversion ${txt.version} passt nicht zu '
            '${own.version}',
      Sighting.found => '${event.name} gefunden',
      Sighting.online =>
        '${event.name} ist online'
            '${event.addresses.isEmpty ? '' : ' (${event.addresses.join(', ')}, Port ${event.port})'}',
    });
  }

  Future<void> _checkNetwork(int session) async {
    final bool isWithoutNetwork;
    try {
      isWithoutNetwork = !await _hasLocalNetwork();
    } catch (_) {
      // Unknown. Better no message than a wrong one.
      return;
    }
    if (session != _session || isWithoutNetwork == _isWithoutNetwork) return;
    _isWithoutNetwork = isWithoutNetwork;
    _logAndNotify(
      isWithoutNetwork ? 'Kein lokales Netz' : 'Lokales Netz wieder da',
    );
  }

  /// Without the own service for [ownServiceTimeout], the local network counts
  /// as unavailable (S-15). The state recovers once the service shows up.
  void _watchOwnService() {
    if (_registry.isOwnServiceVisible) {
      _ownServiceTimer?.cancel();
      _ownServiceTimer = null;
      _isNetworkUnavailable = false;
      return;
    }
    if (_isNetworkUnavailable) return;
    _ownServiceTimer ??= Timer(ownServiceTimeout, () {
      _ownServiceTimer = null;
      _isNetworkUnavailable = true;
      _logAndNotify(
        'Eigener Dienst nach ${ownServiceTimeout.inSeconds} Sekunden nicht '
        'gefunden, lokales Netz nicht verfügbar',
      );
    });
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  void _logAndNotify(String message) {
    if (_isDisposed) return;
    _log.add(message);
    notifyListeners();
  }
}
