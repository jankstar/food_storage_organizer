import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';
import 'package:food_storage_organizer/network/signaling/handshake_result.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

const _networkMessage =
    'Ohne Zugriff auf das lokale Netzwerk kann nicht abgeglichen werden.';

void main() {
  late Harness h;

  Future<void> startApp(WidgetTester tester) async {
    h = Harness();
    // Tall enough to show all sections.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(FoodStorageApp(controller: h.controller));
    await tester.pump();
  }

  Future<void> emit(WidgetTester tester, DiscoveryEvent event) async {
    h.service.emit!(event);
    await tester.pump();
  }

  Future<void> stopApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    await tester.pump();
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
    await check(tester, const Trusted());
    expect(find.text('vertraut'), findsOneWidget);
    expect(find.text('online'), findsNothing);
    await emit(tester, ServiceLost(txt().serviceName));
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
    expect(find.text('vertraut'), findsOneWidget);
    expect(find.text('Erneut versuchen'), findsNothing);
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
