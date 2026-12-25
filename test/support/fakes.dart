import 'dart:async';

import 'package:food_storage_organizer/network/discovery/discovery_controller.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';
import 'package:food_storage_organizer/network/signaling/tcp_listener.dart';

const ownId = '11111111-0000-4000-8000-000000000001';
const peerId = '3f2a0000-0000-4000-8000-000000000002';
final household = householdHashOf('household');

ServiceTxt txt({
  String deviceId = peerId,
  String? householdHash,
  int version = protocolVersion,
  PeerPlatform platform = PeerPlatform.ios,
}) => ServiceTxt(
  version: version,
  householdHash: householdHash ?? household,
  deviceId: deviceId,
  platform: platform,
);

final ownTxt = txt(deviceId: ownId, platform: PeerPlatform.macos);

ServiceSeen seen(ServiceTxt txt, {bool resolved = true}) => ServiceSeen(
  name: txt.serviceName,
  attributes: txt.toAttributes(),
  addresses: resolved ? const ['192.168.1.20', 'fe80::1'] : const [],
  port: resolved ? 50123 : 0,
);

/// Simulated search. Counts running services to detect duplicates.
class FakeDiscoveryService implements DiscoveryService {
  int starts = 0;
  int stops = 0;
  int running = 0;
  int maxRunning = 0;
  final List<ServiceTxt> announced = [];
  void Function(DiscoveryEvent event)? emit;

  /// Holds back start and stop to simulate a slow platform.
  Duration delay = Duration.zero;
  Object? startError;

  @override
  Future<void> start({
    required ServiceTxt own,
    required int port,
    required void Function(DiscoveryEvent event) onEvent,
  }) async {
    starts++;
    running++;
    if (running > maxRunning) maxRunning = running;
    announced.add(own);
    emit = onEvent;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (startError case final error?) throw error;
  }

  @override
  Future<void> stop() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (running > 0) {
      running--;
      stops++;
    }
  }
}

class FakePortListener implements PortListener {
  int openPorts = 0;
  int maxOpenPorts = 0;

  @override
  Future<int> open({required void Function(String message) onNotice}) async {
    openPorts++;
    if (openPorts > maxOpenPorts) maxOpenPorts = openPorts;
    return 50000;
  }

  @override
  Future<void> close() async => openPorts = 0;
}

class Harness {
  final service = FakeDiscoveryService();
  final port = FakePortListener();
  DateTime now = DateTime(2026, 12, 25, 17, 42);

  late final controller = DiscoveryController(
    own: ownTxt,
    service: service,
    portListener: port,
    now: () => now,
  );
}
