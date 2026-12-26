import 'package:drift/drift.dart' show Value;
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/core/app_language.dart';
import 'package:food_storage_organizer/core/shopping_sort.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/features/shopping/shopping_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/languages.dart';

const _input = 'Was brauchst du?';

void main() {
  const mac = TargetPlatformVariant({TargetPlatform.macOS});
  const both = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  });

  late Harness h;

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
    List<ProductDraft> products = const [],
    List<String> texts = const [],
    String language = 'de',
    Size size = const Size(800, 1200),
  }) async {
    h = Harness();
    useLanguages(tester, [language]);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final draft in products) {
      await wait(tester, h.products.create(draft));
    }
    for (final text in texts) {
      h.now = h.now.add(const Duration(minutes: 1));
      await wait(tester, h.shopping.addText(text));
    }
    await tester.pumpWidget(h.app);
    await tester.pumpAndSettle();
  }

  Future<void> stopApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text).last);

  Finder field(String label) => find.widgetWithText(TextField, label);

  Future<void> enter(WidgetTester tester, String label, String text) async {
    await tester.enterText(field(label), text);
    await tester.pumpAndSettle();
  }

  /// Types into the field that has the focus, as with a keyboard.
  Future<void> type(WidgetTester tester, String text) async {
    tester.testTextInput.enterText(text);
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool withMeta = false,
  }) async {
    if (withMeta) await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(key);
    if (withMeta) await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
  }

  /// Entries that are not deleted, by name or text.
  Future<Map<String, ShoppingItemRow>> stored(WidgetTester tester) async {
    final items = await wait(
      tester,
      (h.database.select(
        h.database.shoppingItems,
      )..where((i) => i.deleted.equals(false))).get(),
    );
    final products = await wait(
      tester,
      h.database.select(h.database.products).get(),
    );
    return {
      for (final item in items)
        item.itemText ??
                products.singleWhere((p) => p.id == item.productId).name:
            item,
    };
  }

  Finder tile(String name) => find.widgetWithText(ShoppingTile, name);
  Finder inTile(String name, Finder finder) =>
      find.descendant(of: tile(name), matching: finder);

  /// Shown entries from top to bottom.
  List<String?> shown(WidgetTester tester) => [
    for (final tile in tester.widgetList<ShoppingTile>(
      find.byType(ShoppingTile),
    ))
      tile.entry.name,
  ];

  bool hasInputFocus(WidgetTester tester) =>
      tester.widget<TextField>(field(_input)).focusNode!.hasFocus;

  testWidgets('starts empty and explains how to begin', (tester) async {
    await startApp(tester);
    expect(find.text('Die Einkaufsliste ist leer.'), findsOneWidget);
    expect(find.textContaining('Tippe oben ein'), findsOneWidget);
    expect(find.text('Einkauf abschließen'), findsNothing);
    expect(find.text('Sortierung'), findsNothing);
    await stopApp(tester);
  }, variant: both);

  testWidgets('adds one entry after the other', (tester) async {
    await startApp(
      tester,
      products: const [
        ProductDraft(name: 'Äpfel'),
        ProductDraft(name: 'Apfelsaft', unit: 'l'),
      ],
    );
    await tester.tap(field(_input));
    await type(tester, 'Blumen');
    await submit(tester);
    expect(input(tester), '');
    expect(hasInputFocus(tester), isTrue);
    expect(find.text('„Blumen“ hinzugefügt'), findsOneWidget);
    // Nothing is chosen, so the text itself counts.
    await type(tester, 'apfel');
    expect(find.byType(Card), findsOneWidget);
    await submit(tester);
    expect(hasInputFocus(tester), isTrue);
    await type(tester, 'apfel');
    await tapText(tester, 'Äpfel');
    expect(hasInputFocus(tester), isTrue);
    expect(find.byType(Card), findsNothing);
    await submit(tester);
    final items = await stored(tester);
    expect(items.keys, {'Blumen', 'apfel', 'Äpfel'});
    expect(items['Äpfel']!.productId, isNotNull);

    await enter(tester, _input, 'x' * 121);
    await submit(tester);
    expect(find.text('Höchstens 120 Zeichen.'), findsOneWidget);
    expect(input(tester), 'x' * 121);
    expect(await stored(tester), hasLength(3));
    await stopApp(tester);
  }, variant: both);

  testWidgets('the same again increases, which can be taken back', (
    tester,
  ) async {
    await startApp(
      tester,
      products: const [
        ProductDraft(
          name: 'Mehl',
          unit: 'g',
          packageQuantity: 500000,
          packageUnit: 'g',
        ),
      ],
      texts: ['Mehl'],
    );
    expect(find.text('500 g'), findsOneWidget);
    await enter(tester, _input, 'mehl');
    await submit(tester);
    expect(find.text('„Mehl“ erhöht auf 1000 g'), findsOneWidget);
    expect(find.text('1000 g'), findsOneWidget);
    await tapText(tester, 'Rückgängig');
    expect(find.text('500 g'), findsOneWidget);

    await enter(tester, _input, 'mehl');
    await submit(tester);
    final id = (await stored(tester))['Mehl']!.id;
    await wait(tester, h.shopping.delete(id));
    await tapText(tester, 'Rückgängig');
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Das geht nicht mehr'), findsOneWidget);
    await stopApp(tester);
  });

  testWidgets('a failure keeps the text', (tester) async {
    await startApp(tester);
    await wait(
      tester,
      h.database.customStatement('ALTER TABLE shopping_item RENAME TO gone'),
    );
    await enter(tester, _input, 'Brot');
    await submit(tester);
    expect(
      find.text('Der Eintrag konnte nicht gespeichert werden.'),
      findsOneWidget,
    );
    expect(input(tester), 'Brot');
    await stopApp(tester);
  });

  testWidgets('swiping puts into the cart, back and deletes', (tester) async {
    await startApp(tester, texts: ['Brot', 'Salz']);
    await tester.drag(tile('Brot'), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect((await stored(tester))['Brot']!.status, 'in_cart');
    expect(find.text('Im Wagen'), findsOneWidget);
    expect(shown(tester), ['Salz', 'Brot']);
    await tester.drag(tile('Brot'), const Offset(600, 0));
    await tester.pumpAndSettle();
    expect((await stored(tester))['Brot']!.status, 'open');

    await tester.drag(tile('Brot'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(shown(tester), ['Salz']);
    expect(await stored(tester), hasLength(1));
    expect(find.text('„Brot“ gelöscht'), findsOneWidget);
    await tapText(tester, 'Rückgängig');
    expect(shown(tester), ['Brot', 'Salz']);
    // And once more.
    await tester.drag(tile('Brot'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(shown(tester), ['Salz']);
    await stopApp(tester);
  }, variant: both);

  testWidgets('checkbox, plus, minus and menu', (tester) async {
    await startApp(tester, texts: ['Brot']);
    IconButton button(IconData icon) => tester.widget<IconButton>(
      inTile('Brot', find.widgetWithIcon(IconButton, icon)),
    );
    expect(button(Icons.remove).onPressed, isNull);
    await tap(tester, inTile('Brot', find.byTooltip('Menge erhöhen')));
    expect(find.text('2 × Stück'), findsOneWidget);
    await tap(tester, inTile('Brot', find.byTooltip('Menge verringern')));
    expect(find.text('1 × Stück'), findsOneWidget);

    await tap(tester, inTile('Brot', find.byType(Checkbox)));
    expect((await stored(tester))['Brot']!.status, 'in_cart');
    expect(find.byTooltip('Menge erhöhen'), findsNothing);
    await tap(tester, inTile('Brot', find.byType(Checkbox)));
    expect((await stored(tester))['Brot']!.status, 'open');

    await tester.tap(tile('Brot'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tapText(tester, 'In den Wagen');
    expect((await stored(tester))['Brot']!.status, 'in_cart');
    await tester.longPress(find.text('Brot'));
    await tester.pumpAndSettle();
    expect(find.text('Zurück auf die Liste'), findsOneWidget);
    await tapText(tester, 'Löschen');
    expect(await stored(tester), isEmpty);
    await stopApp(tester);
  });

  testWidgets('shows what one package holds', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final (language, one, two, bottle) in [
      (
        'de',
        '1 × Schachtel (6 Stück)',
        '2 × Schachtel (6 Stück)',
        '1 × Flasche (0,75 l)',
      ),
      ('en', '1 × Box (6 Pieces)', '2 × Box (6 Pieces)', '1 × Bottle (0.75 l)'),
    ]) {
      await startApp(
        tester,
        language: language,
        products: const [
          ProductDraft(
            name: 'Eier',
            unit: 'box',
            packageQuantity: 6000,
            packageUnit: 'piece',
          ),
          ProductDraft(
            name: 'Wein',
            unit: 'bottle',
            packageQuantity: 750,
            packageUnit: 'l',
          ),
        ],
        texts: ['Eier', 'Wein'],
      );
      expect(inTile('Eier', find.text(one)), findsOneWidget);
      expect(inTile('Wein', find.text(bottle)), findsOneWidget);
      expect(find.bySemanticsLabel('Eier, $one'), findsOneWidget);
      await tap(tester, inTile('Eier', find.byIcon(Icons.add)));
      expect(inTile('Eier', find.text(two)), findsOneWidget);
      expect(find.bySemanticsLabel('Eier, $two'), findsOneWidget);

      // Follows the product.
      final id = (await stored(tester))['Eier']!.productId!;
      final original = (await wait(tester, h.products.load(id)))!;
      await wait(
        tester,
        h.products.update(
          id,
          original: original,
          draft: const ProductDraft(
            name: 'Eier',
            unit: 'box',
            packageQuantity: 10000,
            packageUnit: 'piece',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(two.replaceFirst('6', '10')), findsOneWidget);
      await stopApp(tester);
    }
    semantics.dispose();
  }, variant: both);

  testWidgets('package contents fit with large text', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final scale in [1.0, 2.0, 3.1]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await startApp(
        tester,
        products: const [
          ProductDraft(
            name: 'Eier',
            unit: 'box',
            packageQuantity: 6000,
            packageUnit: 'piece',
          ),
        ],
        texts: ['Eier'],
        size: const Size(320, 568),
      );
      // Below the screen with the largest text.
      await tester.scrollUntilVisible(
        find.text('1 × Schachtel (6 Stück)'),
        50,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull, reason: '$scale');
      await stopApp(tester);
    }
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('VoiceOver has the same actions', (tester) async {
    final semantics = tester.ensureSemantics();
    await startApp(tester, texts: ['Brot']);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    final node = tester.getSemantics(find.bySemanticsLabel('Brot, 1 × Stück'));
    final ids = node.getSemanticsData().customSemanticsActionIds!;
    expect(
      {for (final id in ids) CustomSemanticsAction.getAction(id)!.label},
      {'In den Wagen', 'Löschen'},
    );
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    expect(find.bySemanticsLabel(RegExp('1 offener Eintrag')), findsOneWidget);
    for (final area in ['Produkte', 'Haushalt']) {
      expect(find.bySemanticsLabel(RegExp('^$area')), findsWidgets);
    }
    semantics.dispose();
    await stopApp(tester);
  }, variant: both);

  testWidgets('details with unit, note and text', (tester) async {
    await startApp(tester, texts: ['Brot']);
    await tapText(tester, 'Brot');
    expect(find.text('Einzelheiten'), findsOneWidget);
    // Nothing changed, nothing asked.
    await tap(tester, find.byTooltip('Zurück'));
    expect(find.text('Einzelheiten'), findsNothing);

    await tapText(tester, 'Brot');
    await enter(tester, 'Menge', '0');
    await enter(tester, 'Text', ' ');
    await enter(tester, 'Notiz', 'x' * 501);
    await tapText(tester, 'Speichern');
    expect(find.text('Die Menge muss größer als 0 sein.'), findsOneWidget);
    expect(find.text('Bitte einen Text eingeben.'), findsOneWidget);
    expect(find.text('Höchstens 500 Zeichen.'), findsOneWidget);
    await enter(tester, 'Menge', '1.000');
    await tapText(tester, 'Speichern');
    expect(find.textContaining('Mehrdeutig'), findsOneWidget);
    await tap(tester, find.byTooltip('Zurück'));
    expect(find.text('Änderungen verwerfen?'), findsOneWidget);
    await tapText(tester, 'Weiter bearbeiten');

    await enter(tester, 'Menge', '0.125');
    await enter(tester, 'Text', 'Brot dunkel');
    await enter(tester, 'Notiz', 'geschnitten');
    await tap(tester, find.byType(DropdownButtonFormField<String>));
    await tapText(tester, 'Kilogramm');
    await tapText(tester, 'Speichern');
    expect(find.text('0,125 kg'), findsOneWidget);
    expect(find.text('geschnitten'), findsOneWidget);
    final item = (await stored(tester))['Brot dunkel']!;
    expect((item.quantity, item.unit), (125, 'kg'));

    await tapText(tester, 'Brot dunkel');
    await tapText(tester, 'Löschen');
    expect(shown(tester), isEmpty);
    await tapText(tester, 'Rückgängig');
    expect(shown(tester), ['Brot dunkel']);
    await stopApp(tester);
  }, variant: both);

  testWidgets('creates a product from an entry', (tester) async {
    await startApp(tester, texts: ['Brot']);
    await tapText(tester, 'Brot');
    await enter(tester, 'Notiz', 'frisch');
    await tapText(tester, 'Als Produkt anlegen');
    expect(find.widgetWithText(TextField, 'Brot'), findsOneWidget);
    // Cancelled, nothing changed.
    await tap(tester, find.byTooltip('Zurück'));
    expect(find.text('Einzelheiten'), findsOneWidget);
    expect((await stored(tester))['Brot']!.productId, isNull);

    await tapText(tester, 'Als Produkt anlegen');
    await enter(tester, 'Name', 'Vollkornbrot');
    await tapText(tester, 'Speichern');
    expect(find.text('Einzelheiten'), findsOneWidget);
    expect(find.text('Vollkornbrot'), findsOneWidget);
    expect(find.text('Als Produkt anlegen'), findsNothing);
    // The input is still there.
    await tapText(tester, 'Speichern');
    final item = (await stored(tester))['Vollkornbrot']!;
    expect(item.productId, isNotNull);
    expect(item.itemText, isNull);
    expect(item.note, 'frisch');

    // Renamed through the link.
    await tapText(tester, 'Vollkornbrot');
    await tapText(tester, 'Produkt öffnen');
    await enter(tester, 'Name', 'Toast');
    await tapText(tester, 'Speichern');
    expect(find.text('Toast'), findsOneWidget);
    await tap(tester, find.byTooltip('Zurück'));
    expect(shown(tester), ['Toast']);
    await stopApp(tester);
  });

  testWidgets('uses an existing or deleted product for an entry', (
    tester,
  ) async {
    await startApp(tester, texts: ['Brot', 'Salz']);
    // Created after the entries, which would use them otherwise.
    final bread = await wait(
      tester,
      h.products.create(const ProductDraft(name: 'Brot')),
    );
    final salt = await wait(
      tester,
      h.products.create(const ProductDraft(name: 'Salz')),
    );
    await wait(tester, h.products.delete(salt));
    for (final (name, choice, id) in [
      ('Brot', 'Vorhandenes verwenden', bread),
      ('Salz', 'Wiederherstellen', salt),
    ]) {
      await tapText(tester, name);
      await tapText(tester, 'Als Produkt anlegen');
      await tapText(tester, 'Speichern');
      await tapText(tester, choice);
      expect(find.text('Produkt bearbeiten'), findsOneWidget);
      await tap(tester, find.byTooltip('Zurück'));
      expect(find.text('Produkt öffnen'), findsOneWidget);
      await tap(tester, find.byTooltip('Zurück'));
      expect((await stored(tester))[name]!.productId, id);
    }
    await stopApp(tester);
  });

  testWidgets('a product on the list cannot be deleted', (tester) async {
    await startApp(
      tester,
      products: const [ProductDraft(name: 'Reis')],
      texts: ['Reis'],
    );
    await tapText(tester, 'Produkte');
    await tapText(tester, 'Reis');
    await tapText(tester, 'Löschen');
    expect(find.textContaining('Einkaufsliste.'), findsOneWidget);
    await tapText(tester, 'OK');
    await tapText(tester, 'Einkauf');
    await tap(tester, inTile('Reis', find.byType(Checkbox)));
    await tapText(tester, 'Einkauf abschließen');
    await tapText(tester, 'Produkte');
    await tapText(tester, 'Löschen');
    expect(find.text('„Reis“ gelöscht'), findsOneWidget);
    await stopApp(tester);
  });

  testWidgets('completes the shopping and takes it back', (tester) async {
    await startApp(tester, texts: ['Brot', 'Salz']);
    expect(find.text('Einkauf abschließen'), findsNothing);
    await tap(tester, inTile('Brot', find.byType(Checkbox)));
    await tapText(tester, 'Einkauf abschließen');
    expect(shown(tester), ['Salz']);
    expect(find.text('Einkauf abschließen'), findsNothing);
    expect(find.text('Einkauf abgeschlossen'), findsOneWidget);
    await tapText(tester, 'Rückgängig');
    expect(shown(tester), ['Salz', 'Brot']);
    expect(find.text('Einkauf abschließen'), findsOneWidget);
    await stopApp(tester);
  }, variant: both);

  testWidgets('sorts and shows the number of open entries', (tester) async {
    await startApp(
      tester,
      products: const [
        ProductDraft(name: 'Birnen', category: 'food_produce'),
        ProductDraft(name: 'Zimt', category: 'food_spices'),
        ProductDraft(name: 'Grillen', category: 'food_insects'),
      ],
      texts: ['Zimt', 'Grillen', 'Birnen', 'Anderes'],
    );
    expect(find.widgetWithText(Badge, '4'), findsOneWidget);
    expect(shown(tester), ['Zimt', 'Birnen', 'Grillen', 'Anderes']);
    for (final heading in [
      'Gewürze/Salz/Zucker',
      'Kartoffeln/Gemüse/Obst',
      'Unbekannte Kategorie',
      'Ohne Kategorie',
    ]) {
      expect(find.text(heading), findsOneWidget);
    }
    Future<void> sort(String label) async {
      await tap(tester, find.byType(DropdownButtonFormField<ShoppingSort>));
      await tapText(tester, label);
    }

    await sort('Name');
    expect(shown(tester), ['Anderes', 'Birnen', 'Grillen', 'Zimt']);
    expect(find.text('Unbekannte Kategorie'), findsNothing);
    await sort('Zuletzt hinzugefügt');
    expect(shown(tester), ['Anderes', 'Birnen', 'Grillen', 'Zimt']);
    await tap(tester, inTile('Birnen', find.byType(Checkbox)));
    expect(shown(tester), ['Anderes', 'Grillen', 'Zimt', 'Birnen']);
    expect(find.widgetWithText(Badge, '3'), findsOneWidget);
    // Stored.
    final settings = await wait(
      tester,
      h.database.select(h.database.settings).get(),
    );
    expect(
      settings.singleWhere((s) => s.key == 'shopping_sort').value,
      'recent',
    );
    await stopApp(tester);
  }, variant: both);

  testWidgets('keyboard on the Mac', (tester) async {
    await startApp(
      tester,
      products: const [
        ProductDraft(name: 'Reis'),
        ProductDraft(name: 'Reiswaffeln'),
      ],
      texts: ['A', 'B', 'C'],
    );
    await press(tester, LogicalKeyboardKey.keyN, withMeta: true);
    expect(hasInputFocus(tester), isTrue);
    await type(tester, 'reis');
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await submit(tester);
    expect(await stored(tester), contains('Reiswaffeln'));
    // Up again to the text itself.
    await type(tester, 'rei');
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowUp);
    await submit(tester);
    expect(await stored(tester), contains('rei'));

    // Neither key does anything to the list while typing.
    await type(tester, 'x');
    final before = (await stored(tester)).length;
    await press(tester, LogicalKeyboardKey.space);
    await press(tester, LogicalKeyboardKey.backspace);
    expect(await stored(tester), hasLength(before));
    expect(
      (await stored(tester)).values.every((item) => item.status == 'open'),
      isTrue,
    );
    await type(tester, '');

    FocusNode node(String name) =>
        tester.widget<ListTile>(inTile(name, find.byType(ListTile))).focusNode!;
    node('A').requestFocus();
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.space);
    expect((await stored(tester))['A']!.status, 'in_cart');
    // The next one is marked.
    expect(node('B').hasPrimaryFocus, isTrue);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(node('C').hasPrimaryFocus, isTrue);
    await press(tester, LogicalKeyboardKey.backspace);
    expect(await stored(tester), isNot(contains('C')));
    expect(find.text('„C“ gelöscht'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Einzelheiten'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.text('Einzelheiten'), findsNothing);
    await stopApp(tester);
  }, variant: mac);

  testWidgets('500 entries: builds visible ones only, keeps the position', (
    tester,
  ) async {
    await startApp(tester);
    await wait(
      tester,
      h.database.batch((batch) {
        batch.insertAll(h.database.shoppingItems, [
          for (var i = 0; i < 500; i++)
            ShoppingItemsCompanion.insert(
              id: '$i',
              itemText: Value('Eintrag ${'$i'.padLeft(3, '0')}'),
              quantity: 1000,
              unit: 'piece',
              status: 'open',
              addedBy: ownId,
              addedAt: i,
            ),
        ]);
      }),
    );
    await tester.pumpAndSettle();
    expect(tester.widgetList(find.byType(ShoppingTile)).length, lessThan(40));
    await enter(tester, _input, 'halb');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    final before = position.pixels;
    expect(before, greaterThan(4000));
    final name = shown(tester)[10]!;
    await wait(
      tester,
      h.shopping.changeByStep(
        '${int.parse(name.substring(8))}',
        isIncrease: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(inTile(name, find.text('2 × Stück')), findsOneWidget);
    expect(position.pixels, before);
    expect(input(tester), 'halb');
    await stopApp(tester);
  });

  testWidgets('in English, and after changing the language', (tester) async {
    await startApp(tester, language: 'en', texts: ['Bread']);
    await tapText(tester, 'Bread');
    await enter(tester, 'Quantity', '1.5');
    await tap(tester, find.byType(DropdownButtonFormField<String>));
    await tapText(tester, 'Kilogram');
    await tapText(tester, 'Save');
    expect(find.text('1.5 kg'), findsOneWidget);
    expect(find.text('No category'), findsOneWidget);
    await enter(tester, 'What do you need?', 'half');
    await tapText(tester, 'Bread');
    h.settings.setLanguage(AppLanguage.german).ignore();
    await tester.pumpAndSettle();
    // An untouched quantity is shown in the new notation.
    expect(find.widgetWithText(TextField, '1,5'), findsOneWidget);
    await tap(tester, find.byTooltip('Zurück'));
    expect(find.text('1,5 kg'), findsOneWidget);
    expect(input(tester), 'half');
    await stopApp(tester);
  });

  testWidgets('sorts by new categories', (tester) async {
    for (final (language, headings) in [
      (
        'de',
        [
          'Mehl/Reis/Hülsenfrüchte',
          'Brot/Backwaren',
          'Tiefkühlprodukte/Eis',
          'Getränke',
          'Tierbedarf',
          'Sonstiges/Unsortiert',
          'Unbekannte Kategorie',
          'Ohne Kategorie',
        ],
      ),
      (
        'en',
        [
          'Flour/rice/pulses',
          'Bread/bakery',
          'Frozen food/ice cream',
          'Drinks',
          'Pet supplies',
          'Miscellaneous/unsorted',
          'Unknown category',
          'No category',
        ],
      ),
    ]) {
      await startApp(
        tester,
        language: language,
        products: const [
          ProductDraft(name: 'Grillen', category: 'food_insects'),
          ProductDraft(name: 'Dinge'),
          ProductDraft(name: 'Kram', category: 'other_misc'),
          ProductDraft(name: 'Futter', category: 'home_pets'),
          ProductDraft(name: 'Saft', category: 'food_drinks'),
          ProductDraft(name: 'Pizza', category: 'food_frozen'),
          ProductDraft(name: 'Toast', category: 'food_bakery'),
          ProductDraft(name: 'Reis', category: 'food_staples'),
        ],
        texts: [
          'Dinge',
          'Grillen',
          'Kram',
          'Futter',
          'Saft',
          'Pizza',
          'Toast',
          'Reis', //
        ],
      );
      expect(shown(tester), [
        'Reis',
        'Toast',
        'Pizza',
        'Saft',
        'Futter',
        'Kram',
        'Grillen',
        'Dinge',
      ]);
      final tops = [
        for (final heading in headings)
          tester.getTopLeft(find.text(heading)).dy,
      ];
      expect(tops, [...tops]..sort());
      await stopApp(tester);
    }
  }, variant: both);

  testWidgets('long category headings fit with large text', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // The smallest iPhone, and the largest text of iOS.
    for (final scale in [1.0, 2.0, 3.1]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await startApp(
        tester,
        products: const [
          ProductDraft(name: 'Pizza', category: 'home_cleaning'),
        ],
        texts: ['Pizza'],
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull, reason: 'list $scale');
      // With its category below.
      await enter(tester, _input, 'Piz');
      expect(tester.takeException(), isNull, reason: 'suggestion $scale');
      await stopApp(tester);
    }
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('large text on a small screen', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await startApp(
      tester,
      texts: ['Geschirrspülmittel', 'Brot'],
      size: const Size(375, 900),
    );
    await tap(tester, inTile('Brot', find.byType(Checkbox)));
    await enter(tester, _input, 'Brot');
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Geschirrspülmittel'));
    await tester.pumpAndSettle();
    expect(find.text('Einzelheiten'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await stopApp(tester);
  });
}

String input(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField).first).controller!.text;
