import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/discovery/peer_registry.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';

import '../../support/fakes.dart';

void main() {
  late DateTime now;
  late PeerRegistry registry;

  setUp(() {
    now = DateTime(2026, 12, 25, 17, 42);
    registry = PeerRegistry(
      ownDeviceId: ownId,
      householdHash: household,
      now: () => now,
    );
  });

  Sighting see(ServiceTxt txt, {bool resolved = true, String? name}) =>
      registry.serviceSeen(
        serviceName: name ?? txt.serviceName,
        txt: txt,
        addresses: resolved ? const ['192.168.1.20'] : const [],
        port: resolved ? 50123 : 0,
      );

  test('a new service is found', () {
    expect(see(txt(), resolved: false), Sighting.found);
    final peer = registry.peers.single;
    expect(peer.status, PeerStatus.found);
    expect(peer.label, 'iPhone · 3f2a');
    expect(peer.port, isNull);
  });

  test('address and port make it online', () {
    see(txt(), resolved: false);
    expect(see(txt()), Sighting.online);
    final peer = registry.peers.single;
    expect(peer.status, PeerStatus.online);
    expect(peer.addresses, ['192.168.1.20']);
    expect(peer.port, 50123);
  });

  test('an update without addresses keeps it online', () {
    see(txt());
    see(txt(), resolved: false);
    expect(registry.peers.single.status, PeerStatus.online);
    expect(registry.peers.single.port, 50123);
  });

  test('a lost service is offline with time, matched by name', () {
    see(txt());
    expect(registry.serviceLost(txt().serviceName)?.deviceId, peerId);
    final peer = registry.peers.single;
    expect(peer.status, PeerStatus.offline);
    expect(peer.offlineSince, now);
  });

  test('losing an unknown service changes nothing', () {
    see(txt());
    expect(registry.serviceLost('fso-unknown'), isNull);
    expect(registry.peers.single.status, PeerStatus.online);
  });

  test('the offline time does not move', () {
    see(txt());
    registry.serviceLost(txt().serviceName);
    final since = now;
    now = now.add(const Duration(minutes: 5));
    registry.serviceLost(txt().serviceName);
    registry.markAllOffline();
    expect(registry.peers.single.offlineSince, since);
  });

  test('the same id returns to the same entry', () {
    see(txt());
    registry.serviceLost(txt().serviceName);
    see(txt(), resolved: false);
    expect(registry.peers.single.status, PeerStatus.found);
    expect(registry.peers.single.offlineSince, isNull);
    see(txt());
    expect(registry.peers.single.status, PeerStatus.online);
  });

  test('a renamed service stays online when the old name is lost', () {
    see(txt());
    see(txt(), name: 'fso-3f2a0000 (2)');
    expect(registry.serviceLost(txt().serviceName), isNull);
    expect(registry.peers.single.status, PeerStatus.online);
    registry.serviceLost('fso-3f2a0000 (2)');
    expect(registry.peers.single.status, PeerStatus.offline);
  });

  test('the own device is recognized but not listed', () {
    expect(registry.isOwnServiceVisible, isFalse);
    expect(see(ownTxt), Sighting.ownDevice);
    expect(registry.isOwnServiceVisible, isTrue);
    expect(registry.peers, isEmpty);
    registry.serviceLost(ownTxt.serviceName);
    expect(registry.isOwnServiceVisible, isFalse);
  });

  test('a foreign household is ignored', () {
    final foreign = txt(householdHash: householdHashOf('other'));
    expect(see(foreign), Sighting.foreignHousehold);
    expect(registry.peers, isEmpty);
  });

  test('another protocol version is never online', () {
    final other = txt(version: protocolVersion + 1);
    expect(see(other), Sighting.incompatibleVersion);
    expect(registry.peers.single.status, PeerStatus.found);
    expect(registry.peers.single.isCompatible, isFalse);
  });

  test('a peer that changes its version is no longer online', () {
    see(txt());
    see(txt(version: protocolVersion + 1), resolved: false);
    expect(registry.peers.single.status, PeerStatus.found);
  });

  test('removeOffline keeps the other entries', () {
    const otherId = '4b4b0000-0000-4000-8000-000000000003';
    see(txt());
    see(txt(deviceId: otherId));
    registry.serviceLost(txt().serviceName);
    registry.removeOffline();
    expect(registry.peers.single.deviceId, otherId);
  });
}
