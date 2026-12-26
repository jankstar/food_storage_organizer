import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app.dart';
import 'package:food_storage_organizer/app/start.dart';
import 'package:food_storage_organizer/core/app_language.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/data/repositories/settings_repository.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/signaling/handshake_result.dart';
import 'package:material_ui/material_ui.dart';

import '../support/databases.dart';
import '../support/fakes.dart';
import '../support/languages.dart';
import '../support/memory_key_store.dart';

void main() {
  late Harness h;

  void useSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> startApp(
    WidgetTester tester,
    String systemLanguage, {
    AppLanguage language = AppLanguage.system,
    List<ProductDraft> drafts = const [],
    Size size = const Size(800, 1600),
  }) async {
    h = Harness(language: language);
    useLanguages(tester, [systemLanguage]);
    useSize(tester, size);
    // The database needs real time while no page is there to pump.
    await tester.runAsync(() async {
      await h.settings.setLanguage(language);
      for (final draft in drafts) {
        await h.products.create(draft);
      }
    });
    await tester.pumpWidget(h.app);
    await tester.pumpAndSettle();
  }

  Future<void> stopApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> open(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  /// Changes the setting while another page is open.
  Future<void> change(WidgetTester tester, AppLanguage language) async {
    h.settings.setLanguage(language).ignore();
    await tester.pumpAndSettle();
  }

  String input(WidgetTester tester, String label) => tester
      .widget<TextField>(find.widgetWithText(TextField, label))
      .controller!
      .text;

  Future<void> enter(WidgetTester tester, String label, String text) async {
    await tester.enterText(find.widgetWithText(TextField, label), text);
    await tester.pumpAndSettle();
  }

  for (final (system, language, title) in [
    ('de', AppLanguage.english, 'Shopping'),
    ('en', AppLanguage.german, 'Einkauf'),
  ]) {
    testWidgets('${language.name} from the first frame, system is $system', (
      tester,
    ) async {
      useLanguages(tester, [system]);
      final executor = memoryExecutor();
      addTearDown(executor.close);
      final app = await tester.runAsync(() async {
        await SettingsRepository(AppDatabase(executor)).setLanguage(language);
        return createApp(
          services: Harness().services,
          executor: executor,
          keys: MemoryKeyStore(),
          network: unusedNetwork(),
          platform: PeerPlatform.macos,
        );
      });
      // No further frame.
      await tester.pumpWidget(app!);
      expect(find.text(title), findsWidgets);
      await tester.pumpAndSettle();
      expect(find.text(title), findsWidgets);
      await tester.pumpWidget(const SizedBox());
      (app as FoodStorageApp).household.dispose();
      await tester.pump(const Duration(milliseconds: 200));
    });
  }

  test('the language is still there after a restart', () async {
    final directory = Directory.systemTemp.createTempSync('fso_test');
    addTearDown(() => directory.deleteSync(recursive: true));
    final languages = <AppLanguage>[];
    for (var i = 0; i < 2; i++) {
      final executor = NativeDatabase(File('${directory.path}/test.sqlite'));
      final app = await createApp(
        services: Harness().services,
        executor: executor,
        keys: MemoryKeyStore(),
        network: unusedNetwork(),
        platform: PeerPlatform.macos,
      ) as FoodStorageApp;
      languages.add(app.language);
      await app.settings.setLanguage(AppLanguage.english);
      app.household.dispose();
      await executor.close();
    }
    expect(languages, [AppLanguage.system, AppLanguage.english]);
  });

  testWidgets('the choice in household works at once', (tester) async {
    await startApp(tester, 'de');
    await open(tester, 'Haushalt');
    Set<AppLanguage> selected() => tester
        .widget<SegmentedButton<AppLanguage>>(
          find.byType(SegmentedButton<AppLanguage>),
        )
        .selected;
    expect(find.text('Sprache'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(selected(), {AppLanguage.system});

    await open(tester, 'English');
    expect(selected(), {AppLanguage.english});
    // Still the same area, with the languages in their own language.
    for (final text in ['Language', 'System', 'Deutsch', 'App version']) {
      expect(find.text(text), findsOneWidget);
    }
    await open(tester, 'Shopping');
    expect(find.text('The shopping list is empty.'), findsOneWidget);

    await open(tester, 'Household');
    await open(tester, 'Deutsch');
    expect(find.text('App-Version'), findsOneWidget);
    await stopApp(tester);
  });

  testWidgets('the choice fits on a small screen with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await startApp(tester, 'de', size: const Size(320, 2400));
    await open(tester, 'Haushalt');
    expect(find.text('English'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await stopApp(tester);
  });

  testWidgets('a change keeps page and connection, times are translated', (
    tester,
  ) async {
    await startApp(tester, 'de');
    h.service.emit!(const SearchStarted());
    h.service.emit!(seen(txt(deviceId: smallerId)));
    h.service.emit!(ServiceLost(txt(deviceId: smallerId).serviceName));
    h.service.emit!(seen(txt()));
    h.network.dials.last.succeed();
    await tester.pump();
    h.network.verifications.last.complete(const Trusted());
    await tester.pump();
    await tester.pump();
    h.network.open();
    await tester.pump();
    await open(tester, 'Haushalt');
    await open(tester, 'Diagnose');
    expect(find.text('offline seit 17:42'), findsOneWidget);
    expect(h.network.openConnections, 1);

    await change(tester, AppLanguage.english);
    expect(find.text('Device ID'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'^offline since 5:42\sPM$')),
      findsOneWidget,
    );
    expect(h.network.openConnections, 1);
    expect(h.network.connections, hasLength(1));
    expect(h.service.starts, 1);
    expect(h.service.stops, 0);
    await stopApp(tester);
  });

  testWidgets('a change keeps the input of an open form', (tester) async {
    await startApp(
      tester,
      'de',
      drafts: const [
        ProductDraft(
          name: 'Reis',
          packageQuantity: 1500,
          packageUnit: 'kg',
          minStock: 2500,
        ),
      ],
    );
    await open(tester, 'Produkte');
    await open(tester, 'Reis');
    expect(input(tester, 'Inhalt je Packung'), '1,5');

    // Untouched quantities change without counting as input.
    await change(tester, AppLanguage.english);
    expect(input(tester, 'Contents per package'), '1.5');
    expect(input(tester, 'Minimum stock'), '2.5');
    await change(tester, AppLanguage.german);

    await enter(tester, 'Name', 'Basmati');
    await enter(tester, 'Mindestbestand', '3,25');
    await enter(tester, 'EAN', '123');
    // The other areas stay as they are, too.
    await open(tester, 'Haushalt');
    await open(tester, 'English');
    await open(tester, 'Products');
    expect(find.text('Edit product'), findsOneWidget);
    expect(input(tester, 'Name'), 'Basmati');
    expect(input(tester, 'Contents per package'), '1.5');
    expect(input(tester, 'Minimum stock'), '3,25');
    expect(input(tester, 'EAN'), '123');

    await enter(tester, 'EAN', '');
    await open(tester, 'Save');
    expect(find.text('Basmati'), findsOneWidget);
    final row = await tester.runAsync(
      () => h.database.select(h.database.products).getSingle(),
    );
    expect(row!.packageQuantity, 1500);
    expect(row.minStock, 3250);
    await stopApp(tester);
  });

  testWidgets('an untouched form can be left after a change', (tester) async {
    await startApp(
      tester,
      'de',
      drafts: const [ProductDraft(name: 'Reis', minStock: 2500)],
    );
    await open(tester, 'Produkte');
    await open(tester, 'Reis');
    await change(tester, AppLanguage.english);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Edit product'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    await stopApp(tester);
  });

  testWidgets('visible errors are translated', (tester) async {
    await startApp(tester, 'de');
    await open(tester, 'Produkte');
    await tester.tap(find.byTooltip('Neues Produkt'));
    await tester.pumpAndSettle();
    expect(input(tester, 'Inhalt je Packung'), '1,0');
    await enter(tester, 'EAN', '123');
    await tester.tap(find.byTooltip('EAN hinzufügen'));
    await open(tester, 'Speichern');

    List<String?> errors() => [
      for (final field in tester.widgetList<TextField>(find.byType(TextField)))
        ?field.decoration!.errorText,
    ];
    final german = errors();
    expect(german, hasLength(2));
    await change(tester, AppLanguage.english);
    expect(input(tester, 'Contents per package'), '1.0');
    final english = errors();
    expect(english, hasLength(2));
    expect(english.toSet().intersection(german.toSet()), isEmpty);
    await stopApp(tester);
  });

  testWidgets('only "System" follows the system', (tester) async {
    await startApp(tester, 'en');
    expect(find.text('Shopping'), findsWidgets);
    useLanguages(tester, ['de']);
    await tester.pumpAndSettle();
    expect(find.text('Einkauf'), findsWidgets);

    await change(tester, AppLanguage.english);
    expect(find.text('Shopping'), findsWidgets);
    // Not supported: German, but only once the system counts again.
    useLanguages(tester, ['fr']);
    await tester.pumpAndSettle();
    expect(find.text('Shopping'), findsWidgets);
    await change(tester, AppLanguage.system);
    expect(find.text('Einkauf'), findsWidgets);
    await stopApp(tester);
  });
}
