import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/discovery_controller.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/signaling/connection.dart';
import 'package:food_storage_organizer/network/signaling/handshake.dart';
import 'package:food_storage_organizer/network/signaling/handshake_result.dart';
import 'package:food_storage_organizer/network/signaling/peer_connector.dart';
import 'package:food_storage_organizer/network/signaling/signaling_message.dart';

import '../../support/fakes.dart';

/// testWidgets is used for its simulated time.
void main() {
  late Harness h;
  FakeNetwork net() => h.network;

  Future<void> start(WidgetTester tester) async {
    h = Harness();
    h.controller.resume();
    await tester.pump();
    h.service.emit!(seen(ownTxt, resolved: false));
  }

  Future<void> stop(WidgetTester tester) async {
    h.controller.dispose();
    await tester.pump();
    // Time to say goodbye.
    await tester.pump(const Duration(milliseconds: 200));
    expect(h.network.openConnections, 0);
  }

  /// Lets pending futures run without passing time.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  Future<void> outgoing(WidgetTester tester, HandshakeResult result) async {
    net().dials.last.succeed();
    await settle(tester);
    net().verifications.last.complete(result);
    await settle(tester);
  }

  /// Accepts a connection that names [deviceId] in its certificate.
  FakeVerification incoming(String deviceId) {
    h.port.connect!(FakeConnection());
    final verification = net().verifications.last;
    verification.checkDevice(deviceId);
    return verification;
  }

  /// Passes time on an open connection to a peer that is alive.
  Future<void> stayConnected(WidgetTester tester, Duration time) async {
    for (var i = 0; i < time.inSeconds; i += 5) {
      net().receive({'type': 'ping'});
      await tester.pump(const Duration(seconds: 5));
    }
  }

  LinkState link([String deviceId = peerId]) => h.controller.linkOf(deviceId);

  test('IPv4 comes first, unusable addresses are left out', () {
    expect(
      dialOrder([
        'fe80::1',
        'fe80::2%en0',
        '2001:db8::1',
        '192.168.1.21',
        'nonsense',
        '169.254.1.1',
      ]),
      ['192.168.1.21', '169.254.1.1', 'fe80::2%en0', '2001:db8::1'],
    );
  });

  testWidgets('tries the addresses one by one, 3 seconds each', (tester) async {
    await start(tester);
    h.service.emit!(
      ServiceSeen(
        name: txt().serviceName,
        attributes: txt().toAttributes(),
        addresses: const ['2001:db8::1', 'fe80::1', '10.0.0.1', '10.0.0.2'],
        port: 50123,
      ),
    );
    expect(net().dials.map((d) => d.address), ['10.0.0.1']);
    await tester.pump(const Duration(milliseconds: 2900));
    expect(net().dials, hasLength(1));
    await tester.pump(const Duration(milliseconds: 100));
    await settle(tester);
    expect(net().dials.first.isCancelled, isTrue);
    expect(net().dials.map((d) => d.address), ['10.0.0.1', '10.0.0.2']);
    net().dials.last.fail();
    await settle(tester);
    expect(net().dials.last.address, '2001:db8::1');
    expect(net().dials.last.port, 50123);
    await outgoing(tester, const Trusted());
    expect(link(), isA<LinkTrusted>());
    expect(net().dials, hasLength(3));
    expect(h.controller.logText, contains('zu 2001:db8::1: vertraut'));
    await stop(tester);
  });

  testWidgets('waits 1, 2, 4 up to 30 seconds and resolves again', (
    tester,
  ) async {
    await start(tester);
    net().refuseAll = true;
    h.service.emit!(
      ServiceSeen(
        name: txt().serviceName,
        attributes: txt().toAttributes(),
        addresses: const ['10.0.0.1'],
        port: 50123,
      ),
    );
    await settle(tester);
    var rounds = 1;
    for (final seconds in [1, 2, 4, 8, 16, 30, 30]) {
      expect(net().dials, hasLength(rounds));
      expect(h.service.resolvedAgain, hasLength(rounds));
      expect(
        link(),
        rounds < 3 ? isA<LinkUnchecked>() : isA<LinkUnreachable>(),
        reason: 'after $rounds failures',
      );
      await tester.pump(Duration(milliseconds: seconds * 1000 - 100));
      expect(net().dials, hasLength(rounds), reason: 'before $seconds s');
      await tester.pump(const Duration(milliseconds: 100));
      await settle(tester);
      rounds++;
    }
    expect(net().dials, hasLength(rounds));
    expect(h.controller.hasUnreachablePeer, isTrue);
    await stop(tester);
  });

  testWidgets('a retry uses the addresses resolved in the meantime', (
    tester,
  ) async {
    await start(tester);
    net().refuseAll = true;
    h.service.emit!(seen(txt()));
    await settle(tester);
    h.service.emit!(
      ServiceSeen(
        name: txt().serviceName,
        attributes: txt().toAttributes(),
        addresses: const ['10.0.0.7'],
        port: 50999,
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(net().dials.last.address, '10.0.0.7');
    expect(net().dials.last.port, 50999);
    await stop(tester);
  });

  testWidgets('success resets failures and message', (tester) async {
    await start(tester);
    net().refuseAll = true;
    h.service.emit!(seen(txt()));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(link(), isA<LinkUnreachable>());

    net().refuseAll = false;
    await tester.pump(const Duration(seconds: 4));
    await outgoing(tester, const Trusted());
    expect(link(), isA<LinkTrusted>());
    expect(h.controller.hasUnreachablePeer, isFalse);
    net().open();
    final count = net().dials.length;
    await stayConnected(tester, const Duration(minutes: 2));
    expect(net().dials, hasLength(count));

    // A new appearance starts with a clean slate.
    h.service.emit!(ServiceLost(txt().serviceName));
    net().refuseAll = true;
    h.service.emit!(seen(txt()));
    await settle(tester);
    expect(link(), isA<LinkUnchecked>());
    await stop(tester);
  });

  testWidgets('an unfinished check is a failure, never a rejection', (
    tester,
  ) async {
    await start(tester);
    h.service.emit!(seen(txt()));
    for (final seconds in [1, 2, 4]) {
      await outgoing(tester, const Unfinished('Zeitüberschreitung'));
      expect(link(), isNot(isA<LinkRejected>()));
      await tester.pump(Duration(seconds: seconds));
    }
    expect(link(), isA<LinkUnreachable>());
    await stop(tester);
  });

  testWidgets('the larger id waits 15 seconds before it connects', (
    tester,
  ) async {
    await start(tester);
    h.service.emit!(seen(txt(deviceId: smallerId)));
    await tester.pump(const Duration(milliseconds: 14900));
    expect(net().dials, isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(net().dials, hasLength(1));
    await stop(tester);
  });

  testWidgets('an incoming check in time makes the own attempt needless', (
    tester,
  ) async {
    await start(tester);
    h.service.emit!(seen(txt(deviceId: smallerId)));
    await tester.pump(const Duration(seconds: 5));
    incoming(smallerId).complete(const Trusted());
    await settle(tester);
    expect(link(smallerId), isA<LinkTrusted>());
    // The device with the smaller id sends the offer.
    expect(net().connections, isEmpty);
    net().verifications.last.channel.receive(const Offer('peer offer'));
    await settle(tester);
    net().open();
    await stayConnected(tester, const Duration(seconds: 30));
    expect(net().dials, isEmpty);
    await stop(tester);
  });

  testWidgets('a rejected peer is checked again only after it reappears', (
    tester,
  ) async {
    await start(tester);
    h.service.emit!(seen(txt()));
    await outgoing(tester, const Rejected(RejectReason.certificate));
    expect((link() as LinkRejected).reason, RejectReason.certificate);
    await tester.pump(const Duration(minutes: 5));
    h.service.emit!(seen(txt()));
    await settle(tester);
    expect(net().dials, hasLength(1));
    h.port.connect!(FakeConnection());
    expect(
      net().verifications.last.checkDevice(peerId),
      DeviceCheck.alreadyRejected,
    );

    h.service.emit!(ServiceLost(txt().serviceName));
    h.service.emit!(seen(txt()));
    expect(link(), isA<LinkUnchecked>());
    expect(net().dials, hasLength(2));
    await outgoing(tester, const Trusted());
    expect(link(), isA<LinkTrusted>());
    await stop(tester);
  });

  testWidgets('failures of incoming connections are only logged (S-29)', (
    tester,
  ) async {
    await start(tester);
    h.service.emit!(seen(txt()));
    for (final result in const [
      Rejected(RejectReason.certificate),
      Rejected(RejectReason.signature),
      Rejected(RejectReason.byPeer),
      IncompatibleVersion(),
    ]) {
      h.port.connect!(FakeConnection());
      expect(
        net().verifications.last.checkDevice(peerId),
        DeviceCheck.accepted,
      );
      net().verifications.last.complete(result);
      await settle(tester);
      expect(link(), isA<LinkUnchecked>());
    }
    expect(h.controller.logText, contains('Ausweis ungültig'));
    // The own attempt is not affected.
    await outgoing(tester, const Trusted());
    expect(link(), isA<LinkTrusted>());
    await stop(tester);
  });

  testWidgets('two connections at once: the proven identity wins', (
    tester,
  ) async {
    const others = [
      Rejected(RejectReason.signature),
      Unfinished('Verbindung getrennt'),
      Trusted(),
    ];
    for (final other in others) {
      for (final trustedFirst in [true, false]) {
        await start(tester);
        h.service.emit!(seen(txt()));
        net().dials.last.succeed();
        await settle(tester);
        final own = net().verifications.last;
        final theirs = incoming(peerId);
        own.complete(trustedFirst ? const Trusted() : other);
        await settle(tester);
        theirs.complete(trustedFirst ? other : const Trusted());
        await settle(tester);
        expect(link(), isA<LinkTrusted>(), reason: '$other $trustedFirst');
        // No second WebRTC connection and no retry is left behind.
        expect(net().connections, hasLength(1));
        net().open();
        await stayConnected(tester, const Duration(minutes: 1));
        expect(net().dials, hasLength(1));
        await stop(tester);
      }
    }
  });

  testWidgets('an unknown peer changes nothing', (tester) async {
    await start(tester);
    h.port.connect!(FakeConnection());
    final verification = net().verifications.last;
    expect(verification.checkDevice(peerId), DeviceCheck.unknown);
    expect(verification.checkDevice(ownId), DeviceCheck.unknown);
    verification.complete(const Unfinished('Gerät noch nicht gefunden'));
    await settle(tester);
    expect(h.controller.peers, isEmpty);
    expect(h.controller.logText, contains('Eingehend von 192.168.1.99'));
    await stop(tester);
  });

  testWidgets('at most 8 incoming connections are unverified', (tester) async {
    await start(tester);
    final connections = List.generate(9, (_) => FakeConnection());
    connections.forEach(h.port.connect!);
    expect(net().verifications, hasLength(8));
    expect(connections.map((c) => c.isClosed), [
      ...List.filled(8, false),
      true,
    ]);

    net().verifications.first.complete(const Unfinished('x'));
    await settle(tester);
    h.port.connect!(FakeConnection());
    expect(net().verifications, hasLength(9));
    await stop(tester);
  });

  testWidgets('paused ends checks, attempts and waiting times', (tester) async {
    await start(tester);
    h.service.emit!(seen(txt()));
    net().dials.last.succeed();
    await settle(tester);
    final own = net().verifications.last;
    final theirs = incoming(peerId);
    h.service.emit!(seen(txt(deviceId: smallerId)));

    h.controller.pause();
    expect(own.isCancelled, isTrue);
    expect(theirs.isCancelled, isTrue);
    final log = h.controller.logText;
    await tester.pump(const Duration(minutes: 1));
    expect(net().dials, hasLength(1));
    expect(link(), isA<LinkUnchecked>());
    expect(h.controller.logText, log);

    // Late connections of the old session are closed.
    final late = FakeConnection();
    h.port.connect!(late);
    expect(late.isClosed, isTrue);
    await stop(tester);
  });

  testWidgets('a result of the old session does not reach the new one', (
    tester,
  ) async {
    await start(tester);
    h.service.emit!(seen(txt()));
    final oldDial = net().dials.last;
    h.controller.pause();
    expect(oldDial.isCancelled, isTrue);
    h.controller.resume();
    await tester.pump();
    h.service.emit!(seen(txt()));
    await settle(tester);
    expect(net().dials, hasLength(2));
    expect(link(), isA<LinkUnchecked>());
    expect(h.controller.peers.single.status, PeerStatus.online);
    await outgoing(tester, const Trusted());
    expect(link(), isA<LinkTrusted>());
    await stop(tester);
  });

  testWidgets('a trigger can hold back the connection', (tester) async {
    void Function()? connect;
    h = Harness();
    final controller = DiscoveryController(
      own: ownTxt,
      service: h.service,
      portListener: h.port,
      dial: net().dial,
      verify: net().verify,
      createRtc: net().createRtc,
      hasLocalNetwork: () async => true,
      trigger: (_, start) => connect = start,
    );
    controller.resume();
    await tester.pump();
    h.service.emit!(seen(txt()));
    await tester.pump(const Duration(minutes: 1));
    expect(net().dials, isEmpty);
    connect!();
    expect(net().dials, hasLength(1));
    controller.dispose();
    await tester.pump();
  });
}
