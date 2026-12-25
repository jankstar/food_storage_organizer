import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/signaling/connect_policy.dart';
import 'package:food_storage_organizer/network/transport/sync_transport.dart';
import 'package:food_storage_organizer/network/transport/webrtc_transport.dart';

import '../../support/fakes.dart';
import '../../support/world.dart';

/// Two complete devices, from the search to the data channel.
void main() {
  const second = Duration(seconds: 1);

  void setMode(World world, ConnectMode mode) {
    for (final device in world.devices) {
      device.controller.connectMode = mode;
    }
  }

  Future<World> connected(WidgetTester tester) async {
    final world = await World.create(tester);
    await world.appear();
    world.expectConnected();
    return world;
  }

  group('roles', () {
    testWidgets('the smaller id connects and offers', (tester) async {
      final world = await connected(tester);
      expect(world.small.dials, 1);
      expect(world.large.dials, 0);
      expect(
        world.rtcs.values.where((r) => r.hasOffered).map((r) => r.device),
        [world.small],
      );
      await world.dispose();
    });

    testWidgets('the smaller id offers if the larger one connects', (
      tester,
    ) async {
      final world = await World.create(tester);
      setMode(world, ConnectMode.button);
      await world.appear();
      world.large.controller.connect(world.small.deviceId);
      await world.settle();
      world.expectConnected();
      expect(world.small.dials, 0);
      expect(world.large.dials, 1);
      expect(
        world.rtcs.values.where((r) => r.hasOffered).map((r) => r.device),
        [world.small],
      );
      await world.dispose();
    });

    testWidgets('two TCP connections make one WebRTC connection', (
      tester,
    ) async {
      final world = await World.create(tester);
      setMode(world, ConnectMode.button);
      await world.appear();
      world.small.controller.connect(world.large.deviceId);
      world.large.controller.connect(world.small.deviceId);
      await world.settle();
      expect(world.small.dials, 1);
      expect(world.large.dials, 1);
      world.expectConnected();
      await world.pass(const Duration(minutes: 1));
      world.expectConnected();
      expect(world.small.dials + world.large.dials, 2);
      for (final device in world.devices) {
        expect(device.controller.logText, isNot(contains('getrennt')));
        expect(device.controller.logText, isNot(contains('ersetzt')));
      }
      await world.dispose();
    });
  });

  testWidgets('a new offer replaces the old connection', (tester) async {
    final world = await connected(tester);
    // Only the side with the smaller id notices the break.
    final old = world.openRtcs.toList();
    old.firstWhere((r) => r.device == world.small).fail();
    await world.settle();
    expect(world.small.reason, DisconnectReason.lost);
    expect(world.large.isConnected, isTrue);
    await world.pass(second);
    world.expectConnected();
    expect(old.every((r) => r.isClosed), isTrue);
    expect(world.large.controller.logText, contains('Verbindung wird ersetzt'));
    await world.dispose();
  });

  testWidgets('the smaller id replaces a connection the larger one lost', (
    tester,
  ) async {
    final world = await connected(tester);
    // Keeps the smaller id from noticing by itself for a while.
    final old = world.openRtcs.toList();
    await world.pass(const Duration(seconds: 11));
    old.firstWhere((r) => r.device == world.large).fail();
    await world.settle();
    expect(world.large.reason, DisconnectReason.lost);
    expect(world.small.isConnected, isTrue);

    // Within 3 seconds after the last message, it stays with the old one.
    world.large.controller.connect(world.small.deviceId);
    await world.settle();
    expect(world.small.dials + world.large.dials, 2);
    expect(old.first.isClosed && old.last.isClosed, isFalse);
    await world.pass(const Duration(seconds: 5));
    world.expectConnected();
    expect(old.every((r) => r.isClosed), isTrue);
    expect(world.small.controller.logText, contains('Verbindung wird ersetzt'));
    await world.dispose();
  });

  testWidgets('button: "Verbinden" works although the other side holds on', (
    tester,
  ) async {
    for (final bySmall in [true, false]) {
      final world = await connected(tester);
      setMode(world, ConnectMode.button);
      final device = bySmall ? world.small : world.large;
      await world.pass(const Duration(seconds: 4));
      world.openRtcs.firstWhere((r) => r.device == device).fail();
      await world.settle();
      expect(device.reason, DisconnectReason.lost);
      expect(device.other.isConnected, isTrue);
      device.controller.connect(device.other.deviceId);
      await world.settle();
      world.expectConnected();
      await world.dispose();
    }
  });

  testWidgets('a running setup and own connections replace nothing', (
    tester,
  ) async {
    final log = <String>[];
    final net = FakeNetwork();
    final transport = WebRtcTransport(
      ownDeviceId: ownId,
      createRtc: net.createRtc,
      events: TransportEvents(
        onOpened: (_) {},
        onSetupFailed: (_) {},
        onEnded: (_, _) {},
        onRejected: (_, _) {},
      ),
      log: log.add,
      now: DateTime.now,
    );
    await transport.start();
    FakeChannel attach({required bool isOutgoing}) {
      final channel = FakeChannel();
      transport.attach(
        peerId,
        channel,
        label: 'iPhone',
        isOutgoing: isOutgoing,
      );
      return channel;
    }

    attach(isOutgoing: true);
    await tester.pump(const Duration(seconds: 5));
    expect(attach(isOutgoing: false).isFinished, isTrue);

    // Opening counts as receiving.
    net.open();
    await tester.pump(const Duration(milliseconds: 2900));
    expect(attach(isOutgoing: false).isFinished, isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    expect(attach(isOutgoing: true).isFinished, isTrue);
    expect(net.connections, hasLength(1));

    expect(attach(isOutgoing: false).isFinished, isFalse);
    await tester.pump();
    expect(net.connections.map((c) => c.isClosed), [true, false]);
    unawaited(transport.dispose());
    await tester.pump(const Duration(seconds: 1));
    expect(net.openConnections, 0);
  });

  group('automatic', () {
    testWidgets('reconnects after a break', (tester) async {
      final world = await connected(tester);
      for (final rtc in world.openRtcs.toList()) {
        rtc.fail();
      }
      await world.settle();
      expect(world.small.reason, DisconnectReason.lost);
      expect(world.large.reason, DisconnectReason.lost);
      await world.pass(second);
      world.expectConnected();
      await world.dispose();
    });

    testWidgets('waits up to 30 seconds between failed setups', (tester) async {
      final world = await World.create(tester);
      world.isRtcPossible = false;
      // Keeps the larger id from connecting itself.
      world.large.controller.connectMode = ConnectMode.button;
      await world.appear();
      for (final (index, wait) in [1, 2, 4, 8, 16, 30, 30].indexed) {
        expect(world.small.dials, index + 1);
        await world.pass(const Duration(seconds: 15));
        expect(world.small.reason, DisconnectReason.setup);
        await world.pass(Duration(milliseconds: wait * 1000 - 500));
        expect(world.small.dials, index + 1, reason: 'before $wait s');
        await world.pass(const Duration(milliseconds: 500));
      }
      expect(world.small.dials, 8);
      world.isRtcPossible = true;
      await world.pass(const Duration(seconds: 50));
      world.expectConnected();
      await world.dispose();
    });

    testWidgets('silence ends the connection, then it comes back', (
      tester,
    ) async {
      final world = await connected(tester);
      await world.pass(const Duration(minutes: 2));
      world.expectConnected();
      world.large.isCut = true;
      await world.pass(const Duration(seconds: 31));
      expect(world.small.reason, DisconnectReason.silence);
      expect(world.large.reason, DisconnectReason.silence);
      world.large.isCut = false;
      await world.pass(const Duration(seconds: 31));
      world.expectConnected();
      await world.dispose();
    });
  });

  group('button', () {
    testWidgets('does nothing by itself', (tester) async {
      final world = await World.create(tester);
      setMode(world, ConnectMode.button);
      await world.appear();
      await world.pass(const Duration(minutes: 1));
      expect(world.small.dials + world.large.dials, 0);
      expect(world.small.controller.peers, hasLength(1));

      world.small.controller.connect(world.large.deviceId);
      await world.settle();
      world.expectConnected();
      for (final rtc in world.openRtcs.toList()) {
        rtc.fail();
      }
      await world.pass(const Duration(minutes: 1));
      expect(world.small.dials + world.large.dials, 1);
      await world.dispose();
    });

    testWidgets('tries three times after "Verbinden"', (tester) async {
      final world = await World.create(tester);
      setMode(world, ConnectMode.button);
      await world.appear();
      world.large.isCut = true;
      for (final total in [3, 6]) {
        world.small.controller.connect(world.large.deviceId);
        expect(
          world.small.controller.isConnecting(world.large.deviceId),
          isTrue,
        );
        await world.pass(const Duration(minutes: 2));
        expect(world.small.dials, total);
        expect(
          world.small.controller.isConnecting(world.large.deviceId),
          isFalse,
        );
      }
      await world.dispose();
    });

    testWidgets('failed setups count as attempts', (tester) async {
      final world = await World.create(tester);
      setMode(world, ConnectMode.button);
      world.isRtcPossible = false;
      await world.appear();
      world.large.controller.connect(world.small.deviceId);
      await world.pass(const Duration(minutes: 2));
      expect(world.large.dials, 3);
      expect(world.small.dials, 0);
      expect(world.large.reason, DisconnectReason.setup);
      expect(world.openRtcs, isEmpty);
      await world.dispose();
    });

    testWidgets('switching the mode keeps the connection', (tester) async {
      final world = await connected(tester);
      setMode(world, ConnectMode.button);
      await world.pass(const Duration(minutes: 1));
      world.expectConnected();
      setMode(world, ConnectMode.automatic);
      await world.pass(const Duration(minutes: 1));
      world.expectConnected();
      expect(world.rtcs, hasLength(2));
      await world.dispose();
    });

    testWidgets('switching to it ends the retries', (tester) async {
      final world = await World.create(tester);
      world.large.isCut = true;
      await world.appear();
      expect(world.small.dials, 1);
      setMode(world, ConnectMode.button);
      await world.pass(const Duration(minutes: 1));
      expect(world.small.dials + world.large.dials, 1);
      await world.dispose();
    });
  });

  group('"Trennen"', () {
    Future<World> disconnected(
      WidgetTester tester, {
      bool bySmall = true,
    }) async {
      final world = await connected(tester);
      final (one, two) = bySmall
          ? (world.small, world.large)
          : (world.large, world.small);
      one.controller.disconnect(two.deviceId);
      await world.pass(second);
      expect(one.reason, DisconnectReason.user);
      expect(two.reason, DisconnectReason.peer);
      return world;
    }

    testWidgets('keeps both sides apart', (tester) async {
      for (final bySmall in [true, false]) {
        final world = await disconnected(tester, bySmall: bySmall);
        // Further reports of the search change nothing.
        await world.appear();
        await world.pass(const Duration(minutes: 2));
        expect(world.small.dials + world.large.dials, 1);
        expect(world.openRtcs, isEmpty);
        await world.dispose();
      }
    });

    testWidgets('is lifted by "Verbinden" on either side', (tester) async {
      for (final useSmall in [true, false]) {
        final world = await disconnected(tester);
        final device = useSmall ? world.small : world.large;
        device.controller.connect(device.other.deviceId);
        await world.settle();
        world.expectConnected();
        // From now on, both sides restore it again.
        for (final rtc in world.openRtcs.toList()) {
          rtc.fail();
        }
        await world.pass(second);
        world.expectConnected();
        await world.dispose();
      }
    });

    testWidgets('is lifted by switching to automatic', (tester) async {
      final world = await disconnected(tester);
      world.small.controller.connectMode = ConnectMode.button;
      await world.pass(const Duration(seconds: 30));
      expect(world.openRtcs, isEmpty);
      world.small.controller.connectMode = ConnectMode.automatic;
      await world.settle();
      world.expectConnected();
      await world.dispose();
    });

    testWidgets('is lifted when the devices appear anew', (tester) async {
      final world = await disconnected(tester);
      // Seen by one side only, the other one still refuses (S-47).
      world.large.disappear();
      await world.settle();
      world.large.appear();
      await world.pass(const Duration(minutes: 1));
      expect(world.small.reason, DisconnectReason.peer);
      expect(world.openRtcs, isEmpty);

      world.small.disappear();
      world.large.disappear();
      await world.settle();
      await world.appear();
      world.expectConnected();
      await world.dispose();
    });

    testWidgets('during the setup keeps both sides apart', (tester) async {
      for (final bySmall in [true, false]) {
        final world = await World.create(tester);
        world.isRtcPossible = false;
        await world.appear();
        final device = bySmall ? world.small : world.large;
        expect(device.connection, isA<PeerConnecting>());
        device.controller.disconnect(device.other.deviceId);
        await world.settle();
        world.isRtcPossible = true;
        await world.pass(const Duration(minutes: 1));
        expect(device.reason, DisconnectReason.user);
        expect(device.other.reason, DisconnectReason.peer);
        expect(world.small.dials + world.large.dials, 1);
        expect(world.openRtcs, isEmpty);

        device.other.controller.connect(device.deviceId);
        await world.settle();
        world.expectConnected();
        await world.dispose();
      }
    });

    testWidgets('works at any moment of the setup, even if bye is lost', (
      tester,
    ) async {
      final reached = <String>{};
      for (final step in [0, 1, 2, 4, 8, 16, 32, 64, 128, 256, 512]) {
        for (final (bySmall, isLost, reconnectSelf) in [
          (true, false, true),
          (false, false, false),
          (true, true, false),
          (false, true, true),
        ]) {
          final what = 'step $step, small $bySmall, lost $isLost';
          final world = await World.create(tester);
          for (final device in world.devices) {
            device.appear();
          }
          for (var i = 0; i < step; i++) {
            await Future<void>.value();
          }
          final device = bySmall ? world.small : world.large;
          reached.add('${device.connection.runtimeType}');
          world.losesGoodbyes = isLost;
          device.controller.disconnect(device.other.deviceId);
          await world.pass(const Duration(milliseconds: 500));
          world.losesGoodbyes = false;
          await world.pass(const Duration(seconds: 50));
          expect(world.openRtcs, isEmpty, reason: what);
          expect(device.other.reason, DisconnectReason.peer, reason: what);
          final dials = world.small.dials + world.large.dials;
          await world.pass(const Duration(seconds: 40));
          expect(world.small.dials + world.large.dials, dials, reason: what);

          final again = reconnectSelf ? device : device.other;
          again.controller.connect(again.other.deviceId);
          await world.settle();
          world.expectConnected();
          await world.dispose();
        }
      }
      expect(reached, containsAll(['Null', 'PeerConnecting', 'PeerConnected']));
    });

    testWidgets('refuses an automatic connection of a side that missed it', (
      tester,
    ) async {
      for (final bySmall in [true, false]) {
        final world = await connected(tester);
        final device = bySmall ? world.small : world.large;
        // The goodbye gets lost.
        device.other.isCut = true;
        device.controller.disconnect(device.other.deviceId);
        await world.pass(second);
        device.other.isCut = false;
        expect(device.other.isConnected, isTrue);
        await world.pass(const Duration(minutes: 2));
        expect(device.reason, DisconnectReason.user);
        expect(device.other.reason, DisconnectReason.peer);
        expect(device.controller.logText, contains('abgelehnt'));
        expect(device.other.dials, bySmall ? 1 : 2);
        expect(world.openRtcs, isEmpty);
        await world.dispose();
      }
    });

    testWidgets('ends attempts that are under way', (tester) async {
      final world = await World.create(tester);
      world.large.isCut = true;
      await world.appear();
      world.small.controller.connect(world.large.deviceId);
      world.small.controller.disconnect(world.large.deviceId);
      final dials = world.small.dials;
      await world.pass(const Duration(minutes: 1));
      expect(world.small.dials, dials);
      await world.dispose();
    });
  });

  testWidgets('a connected device may leave the search', (tester) async {
    final world = await connected(tester);
    world.small.disappear();
    world.large.disappear();
    await world.pass(const Duration(minutes: 2));
    world.expectConnected();
    // It comes back without a second connection.
    await world.appear();
    await world.pass(const Duration(minutes: 1));
    world.expectConnected();
    expect(world.rtcs, hasLength(2));

    // Once broken, the search decides.
    world.large.disappear();
    for (final rtc in world.openRtcs.toList()) {
      rtc.fail();
    }
    world.small.disappear();
    await world.pass(const Duration(minutes: 1));
    expect(world.openRtcs, isEmpty);
    await world.appear();
    world.expectConnected();
    await world.dispose();
  });

  group('paused', () {
    testWidgets('says goodbye and reconnects after resuming', (tester) async {
      for (final pauseSmall in [true, false]) {
        final world = await connected(tester);
        final device = pauseSmall ? world.small : world.large;
        device.controller.pause();
        await world.settle();
        expect(device.other.reason, DisconnectReason.paused);
        expect(device.connection, isNull);
        await world.pass(second);
        expect(world.openRtcs, isEmpty);
        final dials = device.other.dials;
        await world.pass(const Duration(seconds: 20));
        expect(device.other.dials, dials);

        // The search of the other device missed the interruption.
        device.controller.resume();
        await world.settle();
        await world.appear();
        await world.settle();
        world.expectConnected();
        await world.dispose();
      }
    });

    testWidgets('leaves nothing open at any moment of the setup', (
      tester,
    ) async {
      // Every round pauses a little later: check, setup, connection.
      final reached = <String>{};
      for (var pumps = 0; pumps < 12; pumps++) {
        for (final pauseSmall in [true, false]) {
          final world = await World.create(tester);
          for (final device in world.devices) {
            device.appear();
          }
          for (var i = 0; i < pumps; i++) {
            await Future<void>.value();
            await Future<void>.microtask(() {});
            for (var j = 0; j < pumps * pumps * 8; j++) {
              await Future<void>.value();
            }
          }
          final device = pauseSmall ? world.small : world.large;
          reached.add(device.connection.runtimeType.toString());
          device.controller.pause();
          await world.pass(second);
          expect(
            world.openRtcs.where((r) => r.device == device),
            isEmpty,
            reason: 'after $pumps',
          );
          await world.dispose();
        }
      }
      expect(reached, containsAll(['Null', 'PeerConnecting', 'PeerConnected']));
    });
  });

  testWidgets('the log tells the course but no contents', (tester) async {
    final world = await connected(tester);
    await world.small.controller.sendTestText(world.large.deviceId, 'Geheim');
    await world.pass(const Duration(seconds: 65));
    world.small.controller.disconnect(world.large.deviceId);
    await world.pass(second);
    final log = world.small.controller.logText;
    expect(log, contains('Verbindung wird aufgebaut'));
    expect(log, contains('verbunden nach 0,0 s'));
    expect(log, contains('getrennt nach 1:05 min, von dir getrennt'));
    expect(
      world.large.controller.logText,
      contains('getrennt nach 1:05 min, vom anderen Gerät getrennt'),
    );
    for (final device in world.devices) {
      for (final secret in ['Geheim', 'rtc0', 'rtc1', 'of rtc']) {
        expect(device.controller.logText, isNot(contains(secret)));
      }
    }
    await world.dispose();
  });
}
