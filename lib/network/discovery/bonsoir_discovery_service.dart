import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/services.dart';

import 'discovery_service.dart';
import 'service_txt.dart';

/// [DiscoveryService] based on mDNS/Bonjour.
class BonsoirDiscoveryService implements DiscoveryService {
  BonsoirDiscoveryService({this.retryDelay = const Duration(seconds: 2)});

  static const _maxResolveAttempts = 5;

  /// Pause before services without addresses are resolved again.
  final Duration retryDelay;

  BonsoirDiscovery? _discovery;
  BonsoirBroadcast? _broadcast;
  StreamSubscription<BonsoirDiscoveryEvent>? _discoveryEvents;
  StreamSubscription<BonsoirBroadcastEvent>? _broadcastEvents;
  void Function(DiscoveryEvent event)? _onEvent;

  /// Every service that is currently visible.
  final Map<String, BonsoirService> _visible = {};

  /// Services without addresses. bonsoir does not say which service failed to
  /// resolve, so all of these are retried.
  final Map<String, BonsoirService> _unresolved = {};

  /// Resolve attempts by service name.
  final Map<String, int> _attempts = {};
  Timer? _retryTimer;

  @override
  Future<void> start({
    required ServiceTxt? own,
    required int port,
    required void Function(DiscoveryEvent event) onEvent,
  }) async {
    if (_discovery != null || _broadcast != null) {
      throw StateError('Discovery is already started');
    }
    _onEvent = onEvent;

    final discovery = _discovery = BonsoirDiscovery(
      type: serviceType,
      printLogs: false,
    );
    await discovery.initialize();
    _discoveryEvents = discovery.eventStream!.listen(
      _onDiscoveryEvent,
      onError: _onDiscoveryError,
    );
    await discovery.start();
    if (own == null) return;

    final broadcast = _broadcast = BonsoirBroadcast(
      printLogs: false,
      service: BonsoirService(
        name: own.serviceName,
        type: serviceType,
        port: port,
        attributes: own.toAttributes(),
      ),
    );
    await broadcast.initialize();
    _broadcastEvents = broadcast.eventStream!.listen(
      _onBroadcastEvent,
      onError: (Object error) =>
          _notify('Bekanntmachen fehlgeschlagen: ${_describe(error)}'),
    );
    await broadcast.start();
  }

  @override
  Future<void> resolveAgain(String serviceName) async {
    // Failed first attempts have their own retries (S-16).
    if (_unresolved.containsKey(serviceName)) return;
    if (_visible[serviceName] case final service?) await _resolve(service);
  }

  @override
  Future<void> stop() async {
    _onEvent = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _visible.clear();
    _unresolved.clear();
    _attempts.clear();

    final discovery = _discovery;
    final broadcast = _broadcast;
    final subscriptions = [_discoveryEvents, _broadcastEvents];
    _discovery = null;
    _broadcast = null;
    _discoveryEvents = null;
    _broadcastEvents = null;

    // Both are stopped even if one of them fails.
    await Future.wait([
      for (final subscription in subscriptions) ?subscription?.cancel(),
      ?broadcast?.stop(),
      ?discovery?.stop(),
    ]);
  }

  void _onDiscoveryEvent(BonsoirDiscoveryEvent event) {
    switch (event) {
      case BonsoirDiscoveryStartedEvent():
        _onEvent?.call(const SearchStarted());
      case BonsoirDiscoveryServiceFoundEvent(:final service):
        _emitSeen(service);
        _visible[service.name] = service;
        _unresolved[service.name] = service;
        _attempts[service.name] = 0;
        unawaited(_resolve(service));
      case BonsoirDiscoveryServiceResolvedEvent(:final service):
        _unresolved.remove(service.name);
        // A pending address lookup may still finish after the service is lost.
        if (_visible.containsKey(service.name)) _emitSeen(service);
      case BonsoirDiscoveryServiceUpdatedEvent(:final service):
        _emitSeen(service);
      case BonsoirDiscoveryServiceLostEvent(:final service):
        _visible.remove(service.name);
        _unresolved.remove(service.name);
        _attempts.remove(service.name);
        _onEvent?.call(ServiceLost(service.name));
      case BonsoirDiscoveryServiceResolveFailedEvent():
        _notify('Adresse eines Dienstes konnte nicht ermittelt werden');
        _scheduleRetry();
      case BonsoirDiscoveryStoppedEvent():
        break;
      case BonsoirDiscoveryUnknownEvent(:final id):
        _notify('Unbekanntes Ereignis der Suche: $id');
    }
  }

  void _onDiscoveryError(Object error) {
    // bonsoir uses one error code for everything. Only a failed browser, which
    // is final, carries details.
    if (error is PlatformException && error.details != null) {
      _onEvent?.call(SearchFailed(_describe(error)));
    } else {
      _notify('Fehler der Suche: ${_describe(error)}');
    }
  }

  void _onBroadcastEvent(BonsoirBroadcastEvent event) {
    switch (event) {
      case BonsoirBroadcastStartedEvent(:final service):
        _notify('Bekannt gemacht als ${service.name}');
      case BonsoirBroadcastNameAlreadyExistsEvent(:final service):
        _notify('Dienstname vergeben, neuer Name: ${service.name}');
      default:
        break;
    }
  }

  Future<void> _resolve(BonsoirService service) async {
    final discovery = _discovery;
    if (discovery == null) return;
    _attempts[service.name] = (_attempts[service.name] ?? 0) + 1;
    try {
      await discovery.serviceResolver.resolveService(service);
    } on PlatformException catch (error) {
      _notify('Auflösen von ${service.name} fehlgeschlagen: ${error.message}');
    }
  }

  void _scheduleRetry() {
    _retryTimer ??= Timer(retryDelay, () {
      _retryTimer = null;
      for (final service in _unresolved.values.toList()) {
        if ((_attempts[service.name] ?? 0) < _maxResolveAttempts) {
          unawaited(_resolve(service));
        }
      }
    });
  }

  void _emitSeen(BonsoirService service) => _onEvent?.call(
    ServiceSeen(
      name: service.name,
      attributes: service.attributes,
      addresses: service.hostAddresses,
      port: service.port,
    ),
  );

  void _notify(String message) => _onEvent?.call(DiscoveryNotice(message));

  String _describe(Object error) => error is PlatformException
      ? error.message ?? error.code
      : error.toString();
}
