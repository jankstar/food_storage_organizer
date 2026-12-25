import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app.dart';
import 'package:food_storage_organizer/app/app_version.dart';
import 'package:food_storage_organizer/network/signaling/connect_policy.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/languages.dart';

const _emptyList = 'Die Einkaufsliste ist leer.';
const _noProducts = 'Es gibt noch keine Produkte.';

void main() {
  const mac = TargetPlatformVariant({TargetPlatform.macOS});
  const iPhone = TargetPlatformVariant({TargetPlatform.iOS});
  const both = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  });

  late Harness h;

  Future<void> startApp(WidgetTester tester) async {
    h = Harness();
    useLanguages(tester, ['de']);
    await tester.pumpWidget(
      FoodStorageApp(controller: h.controller, settings: h.settings),
    );
    await tester.pumpAndSettle();
  }

  Future<void> stopApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    await tester.pump();
  }

  Future<void> open(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? modifier = LogicalKeyboardKey.metaLeft,
  }) async {
    if (modifier != null) await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(key);
    if (modifier != null) await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
  }

  Set<ConnectMode> mode(WidgetTester tester) => tester
      .widget<SegmentedButton<ConnectMode>>(
        find.byWidgetPredicate((w) => w is SegmentedButton<ConnectMode>),
      )
      .selected;

  testWidgets('starts with shopping, without storage', (tester) async {
    await startApp(tester);
    expect(find.text(_emptyList), findsOneWidget);
    expect(find.text('Lager'), findsNothing);
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    expect(find.byType(NavigationBar), isMac ? findsNothing : findsOneWidget);
    expect(find.byType(NavigationRail), isMac ? findsOneWidget : findsNothing);

    await open(tester, 'Produkte');
    expect(find.text(_noProducts), findsOneWidget);
    expect(find.text(_emptyList), findsNothing);
    await open(tester, 'Haushalt');
    expect(find.text('App-Version'), findsOneWidget);
    expect(find.text(appVersion), findsOneWidget);
    await stopApp(tester);
  }, variant: both);

  testWidgets('Cmd+1 to Cmd+3 switch on the Mac', (tester) async {
    await startApp(tester);
    await press(tester, LogicalKeyboardKey.digit3);
    expect(find.text('App-Version'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.digit2);
    expect(find.text(_noProducts), findsOneWidget);
    await press(tester, LogicalKeyboardKey.digit1, modifier: null);
    await press(
      tester,
      LogicalKeyboardKey.digit1,
      modifier: LogicalKeyboardKey.controlLeft,
    );
    await press(tester, LogicalKeyboardKey.digit4);
    expect(find.text(_noProducts), findsOneWidget);
    await press(tester, LogicalKeyboardKey.digit1);
    expect(find.text(_emptyList), findsOneWidget);
    await stopApp(tester);
  }, variant: mac);

  testWidgets('no shortcuts on the iPhone', (tester) async {
    await startApp(tester);
    await press(tester, LogicalKeyboardKey.digit2);
    expect(find.text(_emptyList), findsOneWidget);
    await stopApp(tester);
  }, variant: iPhone);

  testWidgets('an area keeps its page while another one is shown', (
    tester,
  ) async {
    await startApp(tester);
    await open(tester, 'Haushalt');
    await open(tester, 'Diagnose');
    expect(find.text('Geräte-ID'), findsOneWidget);
    expect(find.text(ownId), findsOneWidget);
    await open(tester, 'Einkauf');
    expect(find.text('Geräte-ID'), findsNothing);
    await open(tester, 'Haushalt');
    expect(find.text('Geräte-ID'), findsOneWidget);
    // Selecting the area again leads back.
    await open(tester, 'Haushalt');
    expect(find.text('App-Version'), findsOneWidget);
    expect(find.text('Geräte-ID'), findsNothing);
    await stopApp(tester);
  }, variant: both);

  testWidgets('the mode is the same in household and diagnostics', (
    tester,
  ) async {
    await startApp(tester);
    await open(tester, 'Haushalt');
    expect(mode(tester), {ConnectMode.automatic});
    await open(tester, 'Button');
    expect(mode(tester), {ConnectMode.button});
    expect(h.controller.connectMode, ConnectMode.button);

    await open(tester, 'Diagnose');
    expect(mode(tester), {ConnectMode.button});
    await open(tester, 'Automatisch');
    expect(mode(tester), {ConnectMode.automatic});
    expect(h.controller.connectMode, ConnectMode.automatic);
    await open(tester, 'Haushalt');
    expect(mode(tester), {ConnectMode.automatic});
    await stopApp(tester);
  });

  testWidgets('a stored button mode holds from the start', (tester) async {
    h = Harness(connectMode: ConnectMode.button);
    useLanguages(tester, ['de']);
    await h.settings.setConnectMode(ConnectMode.button);
    await tester.pumpWidget(
      FoodStorageApp(controller: h.controller, settings: h.settings),
    );
    // Even before the settings report the mode.
    await tester.pump();
    h.service.emit!(seen(txt()));
    await tester.pump(const Duration(minutes: 1));
    expect(h.network.dials, isEmpty);
    await stopApp(tester);
  });
}
