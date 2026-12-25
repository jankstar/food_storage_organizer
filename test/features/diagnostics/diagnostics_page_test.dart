import 'dart:convert';

import 'package:cryptography/dart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';
import 'package:food_storage_organizer/network/signaling/connect_policy.dart';
import 'package:food_storage_organizer/network/signaling/handshake_result.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/languages.dart';

const _networkMessage =
    'Ohne Zugriff auf das lokale Netzwerk kann nicht abgeglichen werden.';

void main() {
  late Harness h;

  Future<void> startApp(WidgetTester tester) async {
    h = Harness();
    useLanguages(tester, ['de']);
    // Tall enough to show all sections.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      FoodStorageApp(controller: h.controller, settings: h.settings),
    );
    await tester.pump();
    for (final link in ['Haushalt', 'Diagnose']) {
      await tester.tap(find.text(link));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> emit(WidgetTester tester, DiscoveryEvent event) async {
    h.service.emit!(event);
    await tester.pump();
  }

  Future<void> stopApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    await tester.pump();
    // Time to say goodbye.
    await tester.pump(const Duration(milliseconds: 200));
    expect(h.network.openConnections, 0);
  }

  testWidgets('shows own device and an online peer', (tester) async {
    await startApp(tester);
    await emit(tester, const SearchStarted());
    await emit(tester, seen(ownTxt, resolved: false));
    expect(find.text(ownId), findsOneWidget);
    expect(find.text('50000'), findsOneWidget);
    expect(find.text('läuft'), findsOneWidget);
    expect(find.text('Keine Geräte gefunden'), findsOneWidget);

    await emit(tester, seen(txt(), resolved: false));
    expect(find.text('iPhone · 3f2a'), findsOneWidget);
    expect(find.text('gefunden'), findsOneWidget);
    await emit(tester, seen(txt()));
    expect(find.text('online'), findsOneWidget);
    expect(find.text(_networkMessage), findsNothing);
    await stopApp(tester);
  });

  testWidgets('shows an offline peer with time and removes it', (tester) async {
    await startApp(tester);
    await emit(tester, seen(txt()));
    final remove = find.widgetWithText(TextButton, 'Offline entfernen');
    expect(tester.widget<TextButton>(remove).onPressed, isNull);

    await emit(tester, ServiceLost(txt().serviceName));
    expect(find.text('offline seit 17:42'), findsOneWidget);
    final tile = find.widgetWithText(ListTile, 'iPhone · 3f2a');
    expect(tester.widget<ListTile>(tile).enabled, isFalse);

    await tester.tap(remove);
    await tester.pump();
    expect(tile, findsNothing);
    await stopApp(tester);
  });

  testWidgets('shows the network message with the way to the settings', (
    tester,
  ) async {
    await startApp(tester);
    expect(find.text(_networkMessage), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text(_networkMessage), findsOneWidget);
    expect(
      find.textContaining(
        'Einstellungen > Datenschutz & Sicherheit > Lokales Netzwerk',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('WLAN'), findsOneWidget);
    await stopApp(tester);
  });

  testWidgets('shows that there is no network, although the search still '
      'finds this device', (tester) async {
    const message = 'Kein WLAN. Änderungen werden später abgeglichen.';
    await startApp(tester);
    await emit(tester, seen(ownTxt, resolved: false));
    expect(find.text(message), findsNothing);

    h.hasNetwork = false;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text(message), findsOneWidget);
    // Only one message, even if the own service is gone as well.
    await emit(tester, ServiceLost(ownTxt.serviceName));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text(message), findsOneWidget);
    expect(find.text(_networkMessage), findsNothing);

    h.hasNetwork = true;
    await emit(tester, seen(ownTxt, resolved: false));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text(message), findsNothing);
    expect(h.controller.logText, contains('Kein lokales Netz'));
    expect(h.controller.logText, contains('Lokales Netz wieder da'));
    await stopApp(tester);
  });

  testWidgets('asks for an update on another protocol version', (tester) async {
    await startApp(tester);
    await emit(tester, seen(txt(version: protocolVersion + 1)));
    expect(
      find.text('Bitte die App auf allen Geräten aktualisieren.'),
      findsOneWidget,
    );
    expect(find.text('online'), findsNothing);
    await stopApp(tester);
  });

  Future<void> check(WidgetTester tester, HandshakeResult result) async {
    await emit(tester, seen(txt()));
    h.network.dials.last.succeed();
    await tester.pump();
    h.network.verifications.last.complete(result);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('shows a trusted peer, then offline', (tester) async {
    await startApp(tester);
    // The device with the smaller id sends the offer, so nothing happens yet.
    await emit(tester, seen(txt(deviceId: smallerId)));
    h.port.connect!(FakeConnection());
    h.network.verifications.last
      ..checkDevice(smallerId)
      ..complete(const Trusted());
    await tester.pump();
    await tester.pump();
    expect(find.text('vertraut'), findsOneWidget);
    expect(find.text('online'), findsNothing);
    await emit(tester, ServiceLost(txt(deviceId: smallerId).serviceName));
    expect(find.text('vertraut'), findsNothing);
    expect(find.text('offline seit 17:42'), findsOneWidget);
    await stopApp(tester);
  });

  const labels = {
    RejectReason.certificate: 'abgewiesen: Ausweis ungültig',
    RejectReason.signature: 'abgewiesen: Signatur ungültig',
    RejectReason.deviceId: 'abgewiesen: Geräte-ID passt nicht',
    RejectReason.byPeer: 'abgewiesen: Vom anderen Gerät abgewiesen',
  };
  for (final reason in RejectReason.values) {
    testWidgets('shows the rejection reason ${reason.name}', (tester) async {
      await startApp(tester);
      await check(tester, Rejected(reason));
      expect(find.text(labels[reason]!), findsOneWidget);
      await stopApp(tester);
    });
  }

  testWidgets('shows the update hint after a version error', (tester) async {
    await startApp(tester);
    await check(tester, const IncompatibleVersion());
    expect(
      find.text('Bitte die App auf allen Geräten aktualisieren.'),
      findsOneWidget,
    );
    await stopApp(tester);
  });

  testWidgets('shows an unreachable peer and tries again', (tester) async {
    await startApp(tester);
    h.network.refuseAll = true;
    await emit(tester, seen(txt()));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('nicht erreichbar'), findsOneWidget);
    expect(
      find.textContaining('Gerät gefunden, aber nicht erreichbar.'),
      findsOneWidget,
    );

    h.network.refuseAll = false;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pump();
    h.network.dials.last.succeed();
    await tester.pump();
    h.network.verifications.last.complete(const Trusted());
    await tester.pump();
    await tester.pump();
    expect(find.text('verbindet …'), findsOneWidget);
    expect(find.text('Erneut versuchen'), findsNothing);
    await stopApp(tester);
  });

  /// Text button of the only device.
  VoidCallback? action(WidgetTester tester, String label) => tester
      .widget<TextButton>(find.widgetWithText(TextButton, label))
      .onPressed;

  Future<void> connect(WidgetTester tester) async {
    await check(tester, const Trusted());
    h.network.open();
    await tester.pump();
    await tester.pump();
  }

  testWidgets('selects the mode, automatic at first', (tester) async {
    await startApp(tester);
    SegmentedButton<ConnectMode> mode() => tester.widget(
      find.byWidgetPredicate((w) => w is SegmentedButton<ConnectMode>),
    );
    expect(mode().selected, {ConnectMode.automatic});
    await tester.tap(find.text('Button'));
    await tester.pump();
    expect(mode().selected, {ConnectMode.button});

    await emit(tester, seen(txt()));
    expect(h.network.dials, isEmpty);
    expect(find.text('online'), findsOneWidget);
    await tester.tap(find.text('Verbinden'));
    await tester.pump();
    expect(h.network.dials, hasLength(1));
    expect(find.text('verbindet …'), findsOneWidget);
    expect(action(tester, 'Trennen'), isNotNull);
    await stopApp(tester);
  });

  testWidgets('connecting, connected and disconnected by the user', (
    tester,
  ) async {
    await startApp(tester);
    await check(tester, const Trusted());
    expect(find.text('verbindet …'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    h.network.open();
    await tester.pump();
    await tester.pump();
    expect(find.text('verbunden seit 17:42'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.text('Trennen'));
    await tester.pump();
    expect(find.text('getrennt: von dir getrennt'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(action(tester, 'Verbinden'), isNotNull);
    await tester.pump(const Duration(seconds: 1));
    await stopApp(tester);
  });

  final endings = <String, Future<void> Function(WidgetTester)>{
    'vom anderen Gerät getrennt': (_) async =>
        h.network.receive({'type': 'bye', 'reason': 'user'}),
    'Gerät pausiert': (_) async =>
        h.network.receive({'type': 'bye', 'reason': 'paused'}),
    'keine Antwort': (tester) => tester.pump(const Duration(seconds: 30)),
    'Verbindung abgebrochen': (_) async =>
        h.network.connections.last.events.onClosed(),
  };
  for (final MapEntry(key: label, value: end) in endings.entries) {
    testWidgets('shows the reason "$label"', (tester) async {
      await startApp(tester);
      await connect(tester);
      await end(tester);
      await tester.pump();
      await tester.pump();
      expect(find.text('getrennt: $label'), findsOneWidget);
      await emit(tester, ServiceLost(txt().serviceName));
      expect(find.text('getrennt: $label, offline seit 17:42'), findsOneWidget);
      await stopApp(tester);
    });
  }

  testWidgets('shows a failed setup', (tester) async {
    await startApp(tester);
    await check(tester, const Trusted());
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(find.text('getrennt: Aufbau fehlgeschlagen'), findsOneWidget);
    await stopApp(tester);
  });

  testWidgets('a connected device is not shown as offline', (tester) async {
    await startApp(tester);
    await connect(tester);
    await emit(tester, ServiceLost(txt().serviceName));
    expect(find.text('verbunden seit 17:42'), findsOneWidget);
    await tester.tap(find.text('Offline entfernen'));
    await tester.pump();
    expect(find.text('verbunden seit 17:42'), findsOneWidget);
    await stopApp(tester);
  });

  testWidgets('rejected and offline devices cannot be connected', (
    tester,
  ) async {
    await startApp(tester);
    await check(tester, const Rejected(RejectReason.signature));
    expect(action(tester, 'Verbinden'), isNull);
    await emit(tester, ServiceLost(txt().serviceName));
    expect(action(tester, 'Verbinden'), isNull);
    await stopApp(tester);
  });

  testWidgets('sends and shows test messages', (tester) async {
    await startApp(tester);
    await connect(tester);
    final sent = h.network.connections.last.sent;
    await tester.enterText(find.byType(TextField), 'Grüße 🍎');
    await tester.tap(find.text('Senden'));
    await tester.pump();
    final message = jsonDecode(utf8.decode(sent.last)) as Map;
    expect(message['text'], 'Grüße 🍎');
    expect(
      find.text('Testnachricht: gesendet, wartet auf Bestätigung'),
      findsOneWidget,
    );
    h.network.receive({'type': 'test_ack', 'id': message['id'], 'sha256': 'x'});
    await tester.pump();
    await tester.pump();
    expect(find.text('Testnachricht: verändert'), findsOneWidget);

    await tester.tap(find.text('16 KB senden'));
    await tester.pump();
    expect(sent.last, hasLength(16384));
    final id = (jsonDecode(utf8.decode(sent.last)) as Map)['id'];
    h.network.receive({
      'type': 'test_ack',
      'id': id,
      'sha256': const DartSha256()
          .hashSync(sent.last)
          .bytes
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join(),
    });
    await tester.pump();
    await tester.pump();
    expect(find.text('Testnachricht: unverändert angekommen'), findsOneWidget);

    h.network.receive({'type': 'test', 'id': 1, 'text': 'Süßes'});
    await tester.pump();
    await tester.pump();
    expect(find.text('Empfangen: Süßes'), findsOneWidget);
    expect(h.controller.logText, isNot(contains('Süßes')));
    await stopApp(tester);
  });

  testWidgets('copies the event log', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await startApp(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Kopieren'));
    await tester.pump();
    expect(copied, contains('17:42:00  TCP-Port 50000 geöffnet'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await stopApp(tester);
  });
}
