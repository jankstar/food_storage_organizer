import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/discovery_controller.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:food_storage_organizer/network/discovery/event_log.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';

import '../../support/fakes.dart';

/// testWidgets is used for its simulated time.
void main() {
  testWidgets('own service missing for 5 seconds means no network', (
    tester,
  ) async {
    final h = Harness();
    h.controller.resume();
    await tester.pump(const Duration(milliseconds: 4900));
    expect(h.controller.isNetworkUnavailable, isFalse);
    await tester.pump(const Duration(milliseconds: 100));
    expect(h.controller.isNetworkUnavailable, isTrue);

    // Recovers, for example once the permission is granted.
    h.service.emit!(seen(ownTxt, resolved: false));
    expect(h.controller.isNetworkUnavailable, isFalse);
    h.controller.dispose();
    await tester.pump();
  });

  testWidgets('own service found in time', (tester) async {
    final h = Harness();
    h.controller.resume();
    await tester.pump(const Duration(seconds: 1));
    h.service.emit!(seen(ownTxt, resolved: false));
    await tester.pump(const Duration(seconds: 10));
    expect(h.controller.isNetworkUnavailable, isFalse);
    expect(h.controller.peers, isEmpty);

    // Losing it later starts the same check again.
    h.service.emit!(ServiceLost(ownTxt.serviceName));
    await tester.pump(const Duration(seconds: 5));
    expect(h.controller.isNetworkUnavailable, isTrue);
    h.controller.dispose();
    await tester.pump();
  });

  testWidgets('no network message while paused', (tester) async {
    final h = Harness();
    h.controller.resume();
    await tester.pump(const Duration(seconds: 1));
    h.controller.pause();
    await tester.pump(const Duration(seconds: 10));
    expect(h.controller.isNetworkUnavailable, isFalse);
    h.controller.dispose();
  });

  testWidgets('fast changes leave exactly one service', (tester) async {
    final h = Harness();
    h.service.delay = const Duration(milliseconds: 50);
    h.controller.resume();
    await tester.pump(const Duration(milliseconds: 10));
    for (var i = 0; i < 5; i++) {
      h.controller.pause();
      h.controller.resume();
      h.controller.resume();
    }
    await tester.pump(const Duration(seconds: 2));
    expect(h.service.running, 1);
    expect(h.service.maxRunning, 1);
    expect(h.port.openPorts, 1);
    expect(h.port.maxOpenPorts, 1);
    expect(h.controller.port, 50000);

    h.controller.resume();
    h.controller.pause();
    await tester.pump(const Duration(seconds: 2));
    expect(h.service.running, 0);
    expect(h.port.openPorts, 0);
    h.controller.dispose();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('events of an old session are dropped', (tester) async {
    final h = Harness();
    h.controller.resume();
    await tester.pump();
    final oldEmit = h.service.emit!;
    oldEmit(seen(txt()));
    h.controller.pause();
    h.controller.resume();
    oldEmit(seen(txt()));
    expect(h.controller.peers.single.status, PeerStatus.offline);
    h.controller.dispose();
    await tester.pump();
  });

  testWidgets('a failed start is reported and cleaned up', (tester) async {
    final h = Harness();
    h.service.startError = Exception('boom');
    h.controller.resume();
    await tester.pump();
    expect(h.controller.searchState, SearchState.failed);
    expect(h.controller.logText, contains('boom'));
    expect(h.service.running, 0);
    expect(h.port.openPorts, 0);

    h.service.startError = null;
    h.controller.pause();
    h.controller.resume();
    await tester.pump();
    h.service.emit!(const SearchStarted());
    expect(h.controller.searchState, SearchState.running);
    h.controller.dispose();
    await tester.pump();
  });

  testWidgets('invalid attributes and other versions are logged', (
    tester,
  ) async {
    final h = Harness();
    h.controller.resume();
    await tester.pump();
    h.service.emit!(const ServiceSeen(name: 'odd', attributes: {'v': 'x'}));
    expect(h.controller.peers, isEmpty);
    expect(h.controller.logText, contains('odd: Zusatzdaten'));

    h.service.emit!(seen(txt(version: protocolVersion + 1)));
    expect(
      h.controller.logText,
      contains('Protokollversion ${protocolVersion + 1}'),
    );
    expect(h.controller.peers.single.status, PeerStatus.found);
    h.controller.dispose();
    await tester.pump();
  });

  test('the log keeps the last 200 events', () {
    final log = EventLog(now: () => DateTime(2026, 12, 25, 8, 5, 9));
    for (var i = 1; i <= 250; i++) {
      log.add('event $i');
    }
    expect(log.entries, hasLength(200));
    expect(log.entries.first.toString(), '08:05:09  event 51');
    expect(log.entries.last.message, 'event 250');
  });
}
