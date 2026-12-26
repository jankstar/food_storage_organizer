import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/ean/product_lookup.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/data/repositories/shopping_item.dart';
import 'package:food_storage_organizer/features/products/product_image.dart';
import 'package:food_storage_organizer/features/scanner/scan_camera.dart';
import 'package:food_storage_organizer/features/shopping/shopping_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

import '../../support/languages.dart';

const _rice = '4006381333931';
const _unknown = '4001686301265';
const _imageUrl =
    'https://images.openfoodfacts.org/images/products/400/168/630/1265/'
    'front_it.20.400.jpg';
final _found = LookupFound(
  ProductSuggestion(
    name: 'Haribo Goldbären',
    packageQuantity: 200000,
    packageUnit: 'g',
    imageUrl: _imageUrl,
    sourceUrl: Uri.parse('https://world.openfoodfacts.org/product/$_unknown'),
  ),
);

void main() {
  const both = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  });
  const iphone = TargetPlatformVariant({TargetPlatform.iOS});

  late Harness h;
  late List<Object?> vibrations;

  /// Waits for the database, whose timers need the simulated time to go on.
  Future<T> wait<T>(WidgetTester tester, Future<T> future) async {
    var isDone = false;
    future.whenComplete(() => isDone = true).ignore();
    for (var i = 0; i < 2000 && !isDone; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(isDone, isTrue);
    return future;
  }

  Future<void> startApp(
    WidgetTester tester, {
    List<ProductDraft> products = const [
      ProductDraft(name: 'Reis', eans: {_rice}),
    ],
    String language = 'de',
    ScanCameraState? camera,
  }) async {
    h = Harness();
    if (camera != null) h.cameras.state = camera;
    useLanguages(tester, [language]);
    vibrations = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          vibrations.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final draft in products) {
      await wait(tester, h.products.create(draft));
    }
    await tester.pumpWidget(h.app);
    await tester.pumpAndSettle();
  }

  Future<void> stopApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    await tester.pump(const Duration(milliseconds: 200));
    // Nothing stays on.
    expect(h.cameras.on, 0);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text).last);
  Future<void> back(WidgetTester tester) =>
      tap(tester, find.byTooltip('Zurück'));
  Future<void> openScanner(WidgetTester tester) =>
      tap(tester, find.byTooltip('Scannen').last);
  Finder field(String label) => find.widgetWithText(TextField, label);

  Future<void> show(WidgetTester tester, String code) async {
    h.cameras.all.last.show(code);
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, LookupResult result) async {
    h.lookup.answer(result);
    await tester.pumpAndSettle();
  }

  String text(WidgetTester tester, String label) =>
      tester.widget<TextField>(field(label)).controller!.text;

  Future<List<ProductRow>> stored(WidgetTester tester) =>
      wait(tester, h.database.select(h.database.products).get());

  /// Entries that are not deleted.
  Future<List<ShoppingEntry>> entries(WidgetTester tester) async {
    final items = await wait(
      tester,
      (h.database.select(
        h.database.shoppingItems,
      )..where((i) => i.deleted.equals(false))).get(),
    );
    final products = {
      for (final product in await stored(tester)) product.id: product,
    };
    return [
      for (final item in items) ShoppingEntry(item, products[item.productId]),
    ];
  }

  bool isScanning() => h.cameras.on == 1;

  testWidgets('puts known products on the list and stays open', (tester) async {
    await startApp(tester);
    await openScanner(tester);
    expect(isScanning(), isTrue);
    await show(tester, _rice);
    expect(find.text('„Reis“ hinzugefügt, jetzt 1 × Stück'), findsOneWidget);
    // Still in the picture.
    await show(tester, _rice);
    // Misread, and not a product.
    await show(tester, '4006381333932');
    await show(tester, 'https://example.com');
    expect((await entries(tester)).single.quantity, 1000);
    expect(isScanning(), isTrue);
    expect(h.cameras.all, hasLength(1));
    expect(
      vibrations,
      hasLength(
        debugDefaultTargetPlatformOverride == TargetPlatform.iOS ? 1 : 0,
      ),
    );
    expect(h.lookup.eans, isEmpty);

    await tapText(tester, 'Rückgängig');
    expect(await entries(tester), isEmpty);
    await back(tester);
    expect(h.cameras.on, 0);
    await stopApp(tester);
  }, variant: both);

  testWidgets('typed by hand, the same product counts every time', (
    tester,
  ) async {
    await startApp(tester);
    await openScanner(tester);
    for (var i = 0; i < 2; i++) {
      await tester.enterText(field('EAN eintippen'), _rice);
      await tap(tester, find.byTooltip('EAN übernehmen'));
      expect(text(tester, 'EAN eintippen'), '');
    }
    expect(find.text('„Reis“ hinzugefügt, jetzt 2 × Stück'), findsOneWidget);
    await tester.enterText(field('EAN eintippen'), '4006381333932');
    await tap(tester, find.byTooltip('EAN übernehmen'));
    expect(find.textContaining('Die Prüfziffer stimmt nicht'), findsOneWidget);
    expect((await entries(tester)).single.quantity, 2000);
    await stopApp(tester);
  });

  testWidgets('an unknown product: suggestion, saved, back to the scanner', (
    tester,
  ) async {
    await startApp(tester);
    await openScanner(tester);
    await show(tester, _unknown);
    expect(find.text('Neues Produkt'), findsOneWidget);
    expect(h.cameras.on, 0);
    expect(find.text('Suche bei Open Food Facts …'), findsOneWidget);
    expect(find.byTooltip('EAN $_unknown entfernen'), findsOneWidget);
    await answer(tester, _found);
    expect(text(tester, 'Name'), 'Haribo Goldbären');
    expect(text(tester, 'Inhalt je Packung'), '200');
    expect(find.textContaining('Sie stammen von Freiwilligen'), findsOneWidget);
    expect(find.text('Im Internet suchen'), findsNothing);
    expect(
      tester.widget<ProductImage>(find.byType(ProductImage)).url,
      _imageUrl,
    );
    await tapText(tester, 'Produkt bei Open Food Facts ansehen');
    expect(h.openedLinks.single.path, '/product/$_unknown');
    // Nothing is stored before.
    expect(await stored(tester), hasLength(1));

    await tapText(tester, 'Speichern');
    expect(
      find.text('„Haribo Goldbären“ hinzugefügt, jetzt 1 × Stück'),
      findsOneWidget,
    );
    expect(find.text('Halte den Barcode vor die Kamera.'), findsOneWidget);
    expect(isScanning(), isTrue);
    // Has not moved since.
    await show(tester, _unknown);
    final entry = (await entries(tester)).single;
    expect((entry.name, entry.quantity), ('Haribo Goldbären', 1000));
    final product = (await stored(tester))
        .singleWhere((product) => product.id == entry.productId);
    expect(product.imageUrl, _imageUrl);
    expect((product.packageQuantity, product.packageUnit), (200000, 'g'));
    expect(h.lookup.eans, [_unknown]);

    // Known from now on.
    await tester.enterText(field('EAN eintippen'), _unknown);
    await tap(tester, find.byTooltip('EAN übernehmen'));
    expect((await entries(tester)).single.quantity, 2000);
    expect(h.lookup.eans, [_unknown]);

    // The source is still named later.
    await back(tester);
    await tapText(tester, 'Haribo Goldbären');
    await tapText(tester, 'Haribo Goldbären');
    expect(find.text('Produkt bei Open Food Facts ansehen'), findsOneWidget);
    await stopApp(tester);
  }, variant: both);

  testWidgets('leaving the form adds nothing and ends the request', (
    tester,
  ) async {
    await startApp(tester);
    await openScanner(tester);
    await show(tester, _unknown);
    await back(tester);
    // Nothing was typed, so nothing is asked.
    expect(find.text('Änderungen verwerfen?'), findsNothing);
    expect(h.lookup.cancelled, 1);
    expect(isScanning(), isTrue);
    // Too late.
    await answer(tester, _found);

    // An untouched suggestion is no input either.
    await tester.enterText(field('EAN eintippen'), _unknown);
    await tap(tester, find.byTooltip('EAN übernehmen'));
    await answer(tester, _found);
    await back(tester);
    expect(isScanning(), isTrue);
    expect(await entries(tester), isEmpty);
    expect(await stored(tester), hasLength(1));
    await stopApp(tester);
  });

  testWidgets('suggestions fill empty fields only', (tester) async {
    await startApp(tester);
    await openScanner(tester);
    await show(tester, _unknown);
    await tester.enterText(field('Name'), 'Bärchen');
    await tester.enterText(field('Inhalt je Packung'), '3');
    await tester.pumpAndSettle();
    await answer(tester, _found);
    expect(text(tester, 'Name'), 'Bärchen');
    expect(text(tester, 'Inhalt je Packung'), '3');
    await back(tester);
    expect(find.text('Änderungen verwerfen?'), findsOneWidget);
    await tapText(tester, 'Weiter bearbeiten');
    await tapText(tester, 'Speichern');
    final product = (await stored(tester)).last;
    expect(product.name, 'Bärchen');
    expect((product.packageQuantity, product.packageUnit), (3000, 'piece'));
    await stopApp(tester);
  });

  testWidgets('a suggested package survives unit and language', (tester) async {
    await startApp(tester);
    await openScanner(tester);
    await show(tester, _unknown);
    await answer(
      tester,
      const LookupFound(
        ProductSuggestion(packageQuantity: 1500, packageUnit: 'l'),
      ),
    );
    expect(text(tester, 'Name'), '');
    expect(text(tester, 'Inhalt je Packung'), '1,5');
    await tap(
      tester,
      find.ancestor(
        of: find.text('Einheit'),
        matching: find.byWidgetPredicate((w) => w is DropdownButtonFormField),
      ),
    );
    await tapText(tester, 'Flasche');
    expect(text(tester, 'Inhalt je Packung'), '1,5');
    useLanguages(tester, ['en']);
    await tester.pumpAndSettle();
    expect(text(tester, 'Contents per package'), '1.5');
    await stopApp(tester);
  });

  testWidgets('every result has its own message', (tester) async {
    await startApp(tester);
    await openScanner(tester);
    for (final (result, message) in [
      (const LookupUnknown(), 'Open Food Facts kennt diese EAN nicht.'),
      (const LookupOffline(), 'Keine Internetverbindung.'),
      (const LookupTimeout(), 'antwortet nicht rechtzeitig'),
      (const LookupBusy(), 'gerade überlastet'),
      (const LookupFailed(), 'ist fehlgeschlagen'),
    ]) {
      await tester.enterText(field('EAN eintippen'), _unknown);
      await tap(tester, find.byTooltip('EAN übernehmen'));
      await answer(tester, result);
      expect(find.textContaining(message), findsOneWidget);
      expect(find.byTooltip('EAN $_unknown entfernen'), findsOneWidget);
      expect(
        tester.widget<TextField>(field('Name')).focusNode!.hasFocus,
        isTrue,
      );
      if (result is LookupUnknown) {
        await tapText(tester, 'Im Internet suchen');
        expect('${h.openedLinks.single}', contains(_unknown));
        h.canOpenLinks = false;
        await tapText(tester, 'Im Internet suchen');
        expect(
          find.text('Der Browser lässt sich nicht öffnen.'),
          findsOneWidget,
        );
      } else {
        expect(find.text('Im Internet suchen'), findsNothing);
      }
      await back(tester);
    }
    await stopApp(tester);
  });

  testWidgets('a deleted product: cancel, new, restore', (tester) async {
    await startApp(tester);
    final id = (await stored(tester)).single.id;
    await wait(tester, h.products.delete(id));
    await openScanner(tester);
    Future<void> scan() async {
      await tester.enterText(field('EAN eintippen'), _rice);
      await tap(tester, find.byTooltip('EAN übernehmen'));
      expect(
        find.textContaining('gehört zum gelöschten Produkt'),
        findsOneWidget,
      );
      expect(h.cameras.on, 0);
      // Asked before anything is looked up.
      expect(h.lookup.eans, isEmpty);
    }

    await scan();
    await tapText(tester, 'Abbrechen');
    expect(isScanning(), isTrue);
    expect(await entries(tester), isEmpty);
    await scan();
    await tapText(tester, 'Wiederherstellen');
    expect((await entries(tester)).single.productId, id);
    expect((await stored(tester)).single.deleted, isFalse);

    await wait(tester, h.shopping.delete((await entries(tester)).single.id));
    await wait(tester, h.products.delete(id));
    await scan();
    await tapText(tester, 'Neu anlegen');
    expect(h.lookup.eans, [_rice]);
    await answer(tester, const LookupUnknown());
    await tester.enterText(field('Name'), 'Basmati');
    await tapText(tester, 'Speichern');
    final entry = (await entries(tester)).single;
    expect(entry.name, 'Basmati');
    expect((await wait(tester, h.products.findByEan(_rice)))!.name, 'Basmati');
    await stopApp(tester);
  });

  testWidgets('an existing name: the EAN is handed over', (tester) async {
    await startApp(tester);
    await openScanner(tester);
    await show(tester, _unknown);
    await answer(tester, const LookupUnknown());
    await tester.enterText(field('Name'), 'reis');
    await tapText(tester, 'Speichern');
    await tapText(tester, 'Vorhandenes verwenden');
    expect(find.text('Produkt bearbeiten'), findsOneWidget);
    expect(find.byTooltip('EAN $_unknown entfernen'), findsOneWidget);
    expect(h.cameras.on, 0);
    await tapText(tester, 'Speichern');
    expect(isScanning(), isTrue);
    expect((await entries(tester)).single.name, 'Reis');
    expect((await wait(tester, h.products.findByEan(_unknown)))!.name, 'Reis');
    expect(h.lookup.eans, [_unknown]);
    await stopApp(tester);
  });

  testWidgets('from the products: opens the product or the form', (
    tester,
  ) async {
    await startApp(tester);
    await tapText(tester, 'Produkte');
    await openScanner(tester);
    await show(tester, _rice);
    expect(find.text('Produkt bearbeiten'), findsOneWidget);
    expect(h.cameras.on, 0);
    await back(tester);
    expect(find.text('Name oder EAN suchen'), findsOneWidget);
    await openScanner(tester);
    await show(tester, _unknown);
    expect(find.text('Neues Produkt'), findsOneWidget);
    await answer(tester, _found);
    await tapText(tester, 'Speichern');
    expect(find.text('Name oder EAN suchen'), findsOneWidget);
    expect(find.text('Haribo Goldbären'), findsOneWidget);
    expect(await entries(tester), isEmpty);
    await stopApp(tester);
  }, variant: both);

  testWidgets('from the form: fills the EAN only', (tester) async {
    await startApp(tester);
    await tapText(tester, 'Produkte');
    await tap(tester, find.byTooltip('Neues Produkt'));
    await openScanner(tester);
    await show(tester, _unknown);
    expect(find.byTooltip('EAN $_unknown entfernen'), findsOneWidget);
    expect(text(tester, 'Name'), '');
    expect(h.lookup.eans, isEmpty);
    await openScanner(tester);
    await show(tester, _rice);
    expect(find.text('EAN schon vergeben'), findsOneWidget);
    await stopApp(tester);
  }, variant: both);

  testWidgets('the camera is off whenever the scanner is not visible', (
    tester,
  ) async {
    await startApp(tester);
    await openScanner(tester);
    expect(isScanning(), isTrue);
    await tapText(tester, 'Produkte');
    expect(h.cameras.on, 0);
    await tapText(tester, 'Einkauf');
    expect(isScanning(), isTrue);

    final binding = tester.binding;
    // The question for permission does the same.
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(isScanning(), isTrue);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(h.cameras.on, 0);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(h.cameras.on, 0);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(h.cameras.on, 0);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(isScanning(), isTrue);

    // Also while it is still starting.
    await back(tester);
    h.cameras.state = const ScanCameraState(ScanCameraStatus.starting);
    await openScanner(tester);
    expect(find.text('Kamera startet …'), findsOneWidget);
    await back(tester);
    expect(h.cameras.on, 0);
    await stopApp(tester);
  }, variant: iphone);

  testWidgets('without access or camera, the EAN can be typed', (tester) async {
    await startApp(
      tester,
      camera: const ScanCameraState(ScanCameraStatus.denied),
    );
    await openScanner(tester);
    expect(
      find.text('Die App darf die Kamera nicht verwenden.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Datenschutz & Sicherheit > Kamera'),
      findsOneWidget,
    );
    await tester.enterText(field('EAN eintippen'), _rice);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(await entries(tester), hasLength(1));

    // Allowed in the settings by now.
    h.cameras.state = const ScanCameraState(ScanCameraStatus.running);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Halte den Barcode vor die Kamera.'), findsOneWidget);
    for (final (status, message) in [
      (ScanCameraStatus.missing, 'Es wurde keine Kamera gefunden.'),
      (ScanCameraStatus.failed, 'Die Kamera lässt sich nicht starten.'),
    ]) {
      h.cameras.all.last.state.value = ScanCameraState(status);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      expect(field('EAN eintippen'), findsOneWidget);
    }
    await stopApp(tester);
  }, variant: both);

  testWidgets('torch only if there is one', (tester) async {
    await startApp(tester);
    await openScanner(tester);
    expect(find.byTooltip('Taschenlampe einschalten'), findsNothing);
    h.cameras.all.last.state.value = const ScanCameraState(
      ScanCameraStatus.running,
      isTorchOn: false,
    );
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Taschenlampe einschalten'));
    expect(find.byTooltip('Taschenlampe ausschalten'), findsOneWidget);
    await stopApp(tester);
  });

  testWidgets('in English', (tester) async {
    await startApp(tester, language: 'en');
    await tap(tester, find.byTooltip('Scan'));
    expect(
      find.text('Hold the barcode in front of the camera.'),
      findsOneWidget,
    );
    await show(tester, _unknown);
    expect(find.text('Searching Open Food Facts …'), findsOneWidget);
    await answer(tester, const LookupUnknown());
    expect(find.text('Search the internet'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    await tapText(tester, 'Household');
    await tapText(tester, 'Data sources');
    expect(find.textContaining('ODbL'), findsOneWidget);
    await stopApp(tester);
  }, variant: both);

  testWidgets('pictures in lists and form, setting and licenses', (
    tester,
  ) async {
    await startApp(
      tester,
      products: const [
        ProductDraft(
          name: 'Goldbären',
          category: 'food_sweets',
          imageUrl: _imageUrl,
        ),
        ProductDraft(name: 'Reis', category: 'food_staples'),
      ],
    );
    // Nothing exists yet, so the symbol is shown.
    await wait(tester, h.shopping.addText('Goldbären'));
    await tester.pumpAndSettle();
    // By both lists.
    expect(h.images.requests.toSet(), {(_imageUrl, true)});
    expect(find.byType(Image), findsNothing);
    expect(
      find.descendant(
        of: find.byType(ShoppingTile),
        matching: find.byIcon(Icons.restaurant),
      ),
      findsOneWidget,
    );

    await tapText(tester, 'Haushalt');
    await tapText(tester, 'Bilder aus dem Internet laden');
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    expect(h.images.requests.last, (_imageUrl, false));
    h.images.files[_imageUrl] = File('test/none.jpg');
    await tapText(tester, 'Datenquellen');
    expect(find.textContaining('ODbL'), findsOneWidget);
    expect(find.textContaining('CC BY-SA'), findsOneWidget);
    await tapText(tester, 'Bilder');
    expect(h.openedLinks.single.host, 'creativecommons.org');
    await back(tester);

    // An existing copy is shown, decoded in a small size.
    await tapText(tester, 'Bilder aus dem Internet laden');
    await tapText(tester, 'Einkauf');
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as ResizeImage).width, 40);
    await tapText(tester, 'Produkte');
    expect(find.byType(Image), findsOneWidget);
    await tapText(tester, 'Goldbären');
    expect(
      (tester.widget<Image>(find.byType(Image)).image as ResizeImage).width,
      96,
    );
    // Editing something else keeps the picture.
    await tester.enterText(field('Name'), 'Bären');
    await tapText(tester, 'Speichern');
    expect(
      (await stored(tester)).singleWhere((p) => p.name == 'Bären').imageUrl,
      _imageUrl,
    );
    await stopApp(tester);
  }, variant: both);

  testWidgets('500 pictures: asks for the visible ones only', (tester) async {
    await startApp(tester, products: const []);
    await wait(
      tester,
      h.database.batch((batch) {
        batch.insertAll(h.database.products, [
          for (var i = 0; i < 500; i++)
            ProductsCompanion.insert(
              id: '$i',
              name: 'P$i',
              unit: 'piece',
              searchText: 'p$i',
              imageUrl: Value('$_imageUrl?$i'),
            ),
        ]);
      }),
    );
    await tapText(tester, 'Produkte');
    expect(h.images.requests, isNotEmpty);
    expect(h.images.requests.length, lessThan(50));
    await stopApp(tester);
  });
}
