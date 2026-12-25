import 'dart:async';

import 'package:flutter/foundation.dart';

import '../signaling/connection.dart';
import '../signaling/peer_connector.dart';
import '../signaling/tcp_listener.dart';
import '../signaling/verification.dart';
import 'discovery_service.dart';
import 'event_log.dart';
import 'peer.dart';
import 'peer_registry.dart';
import 'service_txt.dart';

/// Decides when a peer that came online is contacted, by calling [connect] now
/// or later (O-4).
typedef ConnectTrigger = void Function(Peer peer, void Function() connect);

/// Contacts every peer as soon as it is online.
void connectWhenOnline(Peer peer, void Function() connect) => connect();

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
    this._trigger = connectWhenOnline,
    DateTime Function() now = DateTime.now,
  }) : _log = EventLog(now: now),
       _registry = PeerRegistry(
         ownDeviceId: own.deviceId,
         householdHash: own.householdHash,
         now: now,
       ) {
    _connector = PeerConnector(
      ownDeviceId: own.deviceId,
      dial: dial,
      verify: verify,
      resolveAgain: _resolveAgain,
      log: _logAndNotify,
      onChanged: notifyListeners,
    );
  }

  /// Time the search has to find the own service (S-15).
  static const ownServiceTimeout = Duration(seconds: 5);

  final ServiceTxt own;
  final DiscoveryService _service;
  final PortListener _portListener;
  final PeerRegistry _registry;
  final EventLog _log;
  final ConnectTrigger _trigger;
  late final PeerConnector _connector;

  /// Peers that are online and were passed to [_trigger].
  final Set<String> _triggered = {};

  Future<void> _queue = Future.value();
  bool _isActive = false;
  bool _isDisposed = false;

  /// Increases with every resume and pause. Work and events that belong to an
  /// older session are dropped.
  int _session = 0;

  Timer? _ownServiceTimer;
  SearchState _searchState = SearchState.stopped;
  int? _port;
  bool _isNetworkUnavailable = false;

  SearchState get searchState => _searchState;
  int? get port => _port;
  bool get isNetworkUnavailable => _isNetworkUnavailable;
  List<Peer> get peers => _registry.peers;
  List<LogEntry> get logEntries => _log.entries;
  String get logText => _log.toText();
  LinkState linkOf(String deviceId) => _connector.stateOf(deviceId);

  /// Whether a visible peer could not be reached three times in a row.
  bool get hasUnreachablePeer => _connector.hasUnreachable;

  void retryUnreachable() => _connector.retryUnreachable();

  /// Starts everything. Does nothing if already active.
  void resume() {
    if (_isActive || _isDisposed) return;
    _isActive = true;
    final session = ++_session;
    _connector.start();
    _searchState = SearchState.starting;
    _log.add('Suche wird gestartet');
    _enqueue(() => _open(session));
    notifyListeners();
  }

  /// Stops everything and marks all peers as offline.
  void pause() {
    if (!_isActive) return;
    _isActive = false;
    _session++;
    _connector.stop();
    _triggered.clear();
    _ownServiceTimer?.cancel();
    _ownServiceTimer = null;
    _isNetworkUnavailable = false;
    _searchState = SearchState.stopped;
    _port = null;
    _registry.markAllOffline();
    _log.add('Suche beendet');
    _enqueue(_close);
    notifyListeners();
  }

  void removeOfflinePeers() {
    _registry.removeOffline();
    notifyListeners();
  }

  @override
  void dispose() {
    pause();
    _isDisposed = true;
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
        _connector.peerGone(peer.deviceId);
        continue;
      }
      _connector.peerVisible(peer);
      if (peer.status == PeerStatus.online && _triggered.add(peer.deviceId)) {
        _trigger(peer, () => _connector.request(peer.deviceId));
      }
    }
  }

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

  void _logAndNotify(String message) {
    if (_isDisposed) return;
    _log.add(message);
    notifyListeners();
  }
}
