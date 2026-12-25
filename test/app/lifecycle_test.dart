import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app.dart';
import 'package:food_storage_organizer/network/discovery/discovery_controller.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';

import '../support/fakes.dart';
import '../support/languages.dart';

/// Steps iOS goes through when the app moves to the background and back.
const _toBackground = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const _toForeground = [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

void main() {
  late Harness h;

  Future<void> startApp(WidgetTester tester) async {
    h = Harness();
    useLanguages(tester, ['de']);
    await tester.pumpWidget(
      FoodStorageApp(controller: h.controller, settings: h.settings),
    );
    await tester.pump();
    h.service.emit!(seen(ownTxt, resolved: false));
    h.service.emit!(seen(txt()));
    await tester.pump();
  }

  void send(WidgetTester tester, List<AppLifecycleState> states) =>
      states.forEach(tester.binding.handleAppLifecycleStateChanged);

  Future<void> change(
    WidgetTester tester,
    List<AppLifecycleState> states,
  ) async {
    send(tester, states);
    await tester.pump();
  }

  Future<void> stopApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    await tester.pump();
  }

  testWidgets('inactive changes nothing', (tester) async {
    await startApp(tester);
    await change(tester, const [AppLifecycleState.inactive]);
    await change(tester, const [AppLifecycleState.resumed]);
    expect(h.service.starts, 1);
    expect(h.service.stops, 0);
    expect(h.controller.peers.single.status, PeerStatus.online);
    await stopApp(tester);
  });

  testWidgets('paused stops, resumed restarts with the same id', (
    tester,
  ) async {
    await startApp(tester);
    await change(tester, _toBackground);
    expect(h.service.running, 0);
    expect(h.port.openPorts, 0);
    expect(h.controller.searchState, SearchState.stopped);
    expect(h.controller.port, isNull);
    expect(h.controller.peers.single.status, PeerStatus.offline);

    await change(tester, _toForeground);
    expect(h.service.running, 1);
    expect(h.port.openPorts, 1);
    expect(h.service.announced.map((own) => own.deviceId), [ownId, ownId]);

    h.service.emit!(seen(txt()));
    expect(h.controller.peers.single.status, PeerStatus.online);
    await stopApp(tester);
  });

  testWidgets('fast changes leave no duplicates', (tester) async {
    await startApp(tester);
    for (var i = 0; i < 4; i++) {
      send(tester, _toBackground);
      send(tester, _toForeground);
    }
    await tester.pump();
    expect(h.service.running, 1);
    expect(h.service.maxRunning, 1);
    expect(h.port.maxOpenPorts, 1);
    await stopApp(tester);
  });
}
