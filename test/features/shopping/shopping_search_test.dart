import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/data/repositories/shopping_item.dart';
import 'package:food_storage_organizer/features/shopping/shopping_input.dart';
import 'package:food_storage_organizer/features/shopping/shopping_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/languages.dart';

void main() {
  const both = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  });
  const iphone = TargetPlatformVariant({TargetPlatform.iOS});
  const mac = TargetPlatformVariant({TargetPlatform.macOS});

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
    // By default tall enough to build all entries.
    Size? size,
  }) async {
    h = Harness();
    useLanguages(tester, [language]);
    tester.view.physicalSize =
        size ??
        (defaultTargetPlatform == TargetPlatform.iOS
            ? const Size(393, 1400)
            : const Size(900, 1400));
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final draft in products) {
      await wait(tester, h.products.create(draft));
    }
    for (final text in texts) {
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

  /// Lets the keyboard take its space, as the system does.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    tester.view.viewInsets =
        defaultTargetPlatform == TargetPlatform.iOS &&
            tester.testTextInput.isVisible
        ? const FakeViewPadding(bottom: 260)
        : FakeViewPadding.zero;
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text).last);

  final input = find.descendant(
    of: find.byType(ShoppingInput),
    matching: find.byType(TextField),
  );

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(input, text);
    await settle(tester);
  }

  Future<void> done(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
  }

  TextField field(WidgetTester tester) => tester.widget<TextField>(input);
  String text(WidgetTester tester) => field(tester).controller!.text;
  bool hasFocus(WidgetTester tester) => field(tester).focusNode!.hasFocus;
  ShoppingMode mode(WidgetTester tester) => tester
      .widget<SegmentedButton<ShoppingMode>>(
        find.byType(SegmentedButton<ShoppingMode>),
      )
      .selected
      .single;

  Finder inTile(String name, Finder finder) => find.descendant(
    of: find.widgetWithText(ShoppingTile, name),
    matching: finder,
  );

  /// Shown entries from top to bottom.
  List<String?> shown(WidgetTester tester) => [
    for (final tile in tester.widgetList<ShoppingTile>(
      find.byType(ShoppingTile),
    ))
      tile.entry.name,
  ];

  Future<List<ShoppingItemRow>> stored(WidgetTester tester) => wait(
    tester,
    (h.database.select(
      h.database.shoppingItems,
    )..where((i) => i.deleted.equals(false))).get(),
  );

  /// As if it came from another device.
  Future<void> change(
    WidgetTester tester,
    String name,
    ShoppingItemsCompanion values,
  ) async {
    await wait(
      tester,
      (h.database.update(
        h.database.shoppingItems,
      )..where((i) => i.itemText.equals(name))).write(values),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('filters by name and note, open entries and the cart', (
    tester,
  ) async {
    await startApp(
      tester,
      products: const [
        ProductDraft(name: 'Äpfel', category: 'food_produce'),
        ProductDraft(name: 'Apfelsaft', category: 'food_drinks'),
        ProductDraft(name: 'Reis', category: 'food_staples'),
      ],
      texts: ['Äpfel', 'Apfelsaft', 'Reis', 'Blumen', 'Apfelmus'],
    );
    await change(
      tester,
      'Blumen',
      const ShoppingItemsCompanion(note: Value('Crème-farben, für Oma')),
    );
    await change(
      tester,
      'Apfelmus',
      const ShoppingItemsCompanion(status: Value('in_cart')),
    );
    expect(mode(tester), ShoppingMode.add);
    expect(find.text('Einkauf abschließen'), findsOneWidget);
    await tapText(tester, 'Suchen');
    expect(mode(tester), ShoppingMode.search);
    expect(shown(tester), hasLength(5));
    expect(find.byTooltip('Hinzufügen'), findsNothing);

    await type(tester, 'APFEL');
    expect(shown(tester), ['Äpfel', 'Apfelsaft', 'Apfelmus']);
    // No suggestions, although there are such products.
    expect(find.byType(Card), findsNothing);
    expect(find.text('Kartoffeln/Gemüse/Obst'), findsOneWidget);
    expect(find.text('Getränke'), findsOneWidget);
    expect(find.text('Im Wagen'), findsOneWidget);
    expect(find.text('Mehl/Reis/Hülsenfrüchte'), findsNothing);
    expect(find.text('Ohne Kategorie'), findsNothing);
    // It would affect hidden entries, too.
    expect(find.text('Einkauf abschließen'), findsNothing);
    // Still all open ones.
    expect(find.widgetWithText(Badge, '4'), findsOneWidget);

    await type(tester, ' creme ');
    expect(shown(tester), ['Blumen']);
    await type(tester, 'oma');
    expect(shown(tester), ['Blumen']);

    await type(tester, '   ');
    expect(shown(tester), hasLength(5));
    expect(find.text('Einkauf abschließen'), findsOneWidget);

    await type(tester, 'reis');
    expect(shown(tester), ['Reis']);
    await tap(tester, find.byTooltip('Suche leeren'));
    expect(text(tester), '');
    expect(shown(tester), hasLength(5));
    expect(hasFocus(tester), isTrue);
    await stopApp(tester);
  }, variant: both);

  testWidgets('keeps the order', (tester) async {
    await startApp(tester, texts: ['Apfelmus', 'Brot', 'Apfel']);
    await tapText(tester, 'Suchen');
    await type(tester, 'apfel');
    expect(shown(tester), ['Apfel', 'Apfelmus']);
    await tap(tester, find.byWidgetPredicate((w) => w is DropdownButton));
    await tapText(tester, 'Name');
    expect(shown(tester), ['Apfel', 'Apfelmus']);
    expect(find.text('Ohne Kategorie'), findsNothing);
    expect(text(tester), 'apfel');
    await stopApp(tester);
  });

  testWidgets('"Done" never adds anything', (tester) async {
    await startApp(tester, texts: ['Brot', 'Salz']);
    await tapText(tester, 'Suchen');
    for (final (search, result) in [
      ('brot', ['Brot']),
      ('xyz', <String>[]),
      ('', ['Brot', 'Salz']),
    ]) {
      await tap(tester, input);
      await type(tester, search);
      await done(tester);
      expect(shown(tester), result);
      expect(text(tester), search);
      // On the Mac there is no keyboard to close.
      expect(
        tester.testTextInput.isVisible,
        defaultTargetPlatform == TargetPlatform.macOS,
      );
    }
    expect(await stored(tester), hasLength(2));
    await stopApp(tester);
  }, variant: both);

  testWidgets('changing the mode keeps text and keyboard', (tester) async {
    await startApp(
      tester,
      products: const [ProductDraft(name: 'Brotkorb')],
      texts: ['Brot', 'Salz'],
    );
    await tap(tester, input);
    await type(tester, 'brot');
    expect(find.byType(Card), findsOneWidget);
    expect(shown(tester), ['Brot', 'Salz']);
    await tapText(tester, 'Suchen');
    expect(text(tester), 'brot');
    expect(hasFocus(tester), isTrue);
    expect(find.byType(Card), findsNothing);
    expect(shown(tester), ['Brot']);
    await tapText(tester, 'Einfügen');
    expect(text(tester), 'brot');
    expect(hasFocus(tester), isTrue);
    expect(find.byType(Card), findsOneWidget);
    expect(shown(tester), ['Brot', 'Salz']);
    await tapText(tester, 'Brotkorb');
    expect(shown(tester), ['Brot', 'Brotkorb', 'Salz']);
    await stopApp(tester);

    // Not stored.
    await startApp(tester);
    expect(mode(tester), ShoppingMode.add);
    await stopApp(tester);
  }, variant: both);

  testWidgets('all actions work in the result', (tester) async {
    await startApp(tester, texts: ['Brot', 'Brötchen', 'Salz']);
    await tapText(tester, 'Suchen');
    await type(tester, 'brot');
    expect(shown(tester), ['Brot', 'Brötchen']);

    await tap(tester, inTile('Brot', find.byType(Checkbox)));
    expect(shown(tester), ['Brötchen', 'Brot']);
    expect(find.text('Im Wagen'), findsOneWidget);
    expect(find.widgetWithText(Badge, '2'), findsOneWidget);
    await tap(tester, inTile('Brötchen', find.byTooltip('Menge erhöhen')));
    expect(find.text('2 × Stück'), findsOneWidget);

    await tapText(tester, 'Brötchen');
    await tester.enterText(find.widgetWithText(TextField, 'Notiz'), 'Mohn');
    await tapText(tester, 'Speichern');
    expect(find.text('Mohn'), findsOneWidget);
    expect(text(tester), 'brot');

    // Swiped away, the last one of the result.
    await type(tester, 'mohn');
    expect(shown(tester), ['Brötchen']);
    await tester.drag(find.text('Brötchen'), const Offset(-700, 0));
    await settle(tester);
    expect(find.text('Nicht auf der Liste'), findsOneWidget);
    await tapText(tester, 'Rückgängig');
    expect(shown(tester), ['Brötchen']);
    expect(mode(tester), ShoppingMode.search);

    // No longer fits.
    await tapText(tester, 'Brötchen');
    await tester.enterText(find.widgetWithText(TextField, 'Notiz'), '');
    await tapText(tester, 'Speichern');
    expect(shown(tester), isEmpty);
    await stopApp(tester);
  }, variant: both);

  testWidgets('changes of the database appear if they fit', (tester) async {
    await startApp(tester, texts: ['Brot', 'Salz']);
    await tapText(tester, 'Suchen');
    await type(tester, 'brot');
    await wait(tester, h.shopping.addText('Mehl'));
    await tester.pumpAndSettle();
    expect(shown(tester), ['Brot']);
    await wait(tester, h.shopping.addText('Knäckebrot'));
    await tester.pumpAndSettle();
    expect(shown(tester), ['Brot', 'Knäckebrot']);
    await change(
      tester,
      'Salz',
      const ShoppingItemsCompanion(note: Value('fürs Brot')),
    );
    expect(shown(tester), ['Brot', 'Knäckebrot', 'Salz']);
    await change(
      tester,
      'Brot',
      const ShoppingItemsCompanion(itemText: Value('Kuchen')),
    );
    expect(shown(tester), ['Knäckebrot', 'Salz']);
    await stopApp(tester);
  });

  testWidgets('puts what was not found on the list', (tester) async {
    for (final (language, search, missing, put, added) in [
      (
        'de',
        'Suchen',
        'Nicht auf der Liste',
        '„Rote Rüben“ auf die Liste setzen',
        '„Rote Rüben“ hinzugefügt',
      ),
      (
        'en',
        'Search',
        'Not on the list',
        'Put “Rote Rüben” on the list',
        '“Rote Rüben” added',
      ),
    ]) {
      await startApp(tester, language: language, texts: ['Brot']);
      await tapText(tester, search);
      await tap(tester, input);
      await type(tester, ' Rote  Rüben ');
      expect(find.text(missing), findsOneWidget);
      await tapText(tester, put);
      expect(find.text(added), findsOneWidget);
      expect(mode(tester), ShoppingMode.add);
      expect(text(tester), '');
      // Ready for the next one.
      expect(hasFocus(tester), isTrue);
      expect(shown(tester), ['Brot', 'Rote Rüben']);
      await stopApp(tester);
    }
  }, variant: both);

  testWidgets('uses the product with this name', (tester) async {
    await startApp(tester, products: const [ProductDraft(name: 'Reis')]);
    await tapText(tester, 'Suchen');
    // An empty list is still explained.
    expect(find.text('Die Einkaufsliste ist leer.'), findsOneWidget);
    await type(tester, '  ');
    expect(find.text('Die Einkaufsliste ist leer.'), findsOneWidget);
    await type(tester, 'reis');
    await tapText(tester, '„reis“ auf die Liste setzen');
    expect((await stored(tester)).single.productId, isNotNull);
    expect(shown(tester), ['Reis']);
    await stopApp(tester);
  });

  testWidgets('a text that is too long or not saved stays', (tester) async {
    await startApp(tester, texts: ['Brot']);
    await tapText(tester, 'Suchen');
    final long = 'x' * 121;
    await type(tester, long);
    final button = find.byType(FilledButton);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tap(tester, button);
    expect(find.text('Höchstens 120 Zeichen.'), findsOneWidget);
    expect(text(tester), long);
    expect(await stored(tester), hasLength(1));

    await type(tester, 'Mehl');
    expect(find.text('Höchstens 120 Zeichen.'), findsNothing);
    await wait(
      tester,
      h.database.customStatement('ALTER TABLE shopping_item RENAME TO gone'),
    );
    await tap(tester, button);
    expect(
      find.text('Der Eintrag konnte nicht gespeichert werden.'),
      findsOneWidget,
    );
    expect(text(tester), 'Mehl');
    await stopApp(tester);
  });

  testWidgets('a click on a mode sets the cursor only on the Mac', (
    tester,
  ) async {
    await startApp(tester, texts: ['Brot', 'Salz']);
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    // Another mode, then the current one.
    for (final (label, expected) in [
      ('Suchen', ShoppingMode.search),
      ('Suchen', ShoppingMode.search),
      ('Einfügen', ShoppingMode.add),
      ('Einfügen', ShoppingMode.add),
    ]) {
      field(tester).focusNode!.unfocus();
      await tester.pumpAndSettle();
      expect(hasFocus(tester), isFalse);
      await tapText(tester, label);
      expect(mode(tester), expected);
      expect(hasFocus(tester), isMac, reason: label);
    }
    await stopApp(tester);
  }, variant: both);

  testWidgets('shortcuts on the Mac', (tester) async {
    await startApp(tester, texts: ['Brot', 'Salz']);
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await settle(tester);
    }

    expect(hasFocus(tester), isFalse);
    await press(LogicalKeyboardKey.keyF);
    expect(mode(tester), ShoppingMode.search);
    expect(hasFocus(tester), isTrue);
    await type(tester, 'brot');
    expect(shown(tester), ['Brot']);
    field(tester).focusNode!.unfocus();
    await tester.pumpAndSettle();
    await press(LogicalKeyboardKey.keyN);
    expect(mode(tester), ShoppingMode.add);
    expect(hasFocus(tester), isTrue);
    expect(text(tester), 'brot');
    expect(shown(tester), ['Brot', 'Salz']);
    // Not from another area.
    await tapText(tester, 'Produkte');
    await press(LogicalKeyboardKey.keyF);
    await tapText(tester, 'Einkauf');
    expect(mode(tester), ShoppingMode.add);
    await stopApp(tester);
  }, variant: mac);

  testWidgets('VoiceOver names the mode', (tester) async {
    final semantics = tester.ensureSemantics();
    await startApp(tester);
    void check({required bool isSearching}) {
      for (final (label, isSelected) in [
        ('Einfügen', !isSearching),
        ('Suchen', isSearching),
      ]) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(
            label: label,
            isButton: true,
            isSelected: isSelected,
            hasTapAction: true,
          ),
        );
      }
    }

    check(isSearching: false);
    await tapText(tester, 'Suchen');
    check(isSearching: true);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
    await stopApp(tester);
  }, variant: both);

  testWidgets('another search begins at the top', (tester) async {
    await startApp(tester, texts: [for (var i = 100; i < 160; i++) 'Brot $i']);
    await tapText(tester, 'Suchen');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.text('Brot 100'), findsNothing);
    await type(tester, 'brot');
    expect(find.text('Brot 100'), findsOneWidget);
    await stopApp(tester);
  });

  testWidgets('fits with large text and the keyboard', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final scale in [1.0, 2.0, 3.1]) {
      for (final language in ['de', 'en']) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await startApp(
          tester,
          language: language,
          texts: ['Brot', 'Salz'],
          size: const Size(320, 568),
        );
        await change(
          tester,
          'Brot',
          const ShoppingItemsCompanion(status: Value('in_cart')),
        );
        final reason = '$scale $language';
        void check() => expect(tester.takeException(), isNull, reason: reason);
        check();
        await tester.ensureVisible(input);
        await tester.pumpAndSettle();
        await tap(tester, input);
        expect(tester.testTextInput.isVisible, isTrue);
        check();
        await tester.ensureVisible(find.byIcon(Icons.search));
        await tester.pumpAndSettle();
        await tap(tester, find.byIcon(Icons.search));
        expect(mode(tester), ShoppingMode.search);
        check();
        for (final search in ['brot', 'Geschirrspülmittel']) {
          await type(tester, search);
          check();
        }
        await done(tester);
        check();
        // Back without the keyboard and the filter.
        await type(tester, '');
        await done(tester);
        expect(find.byIcon(Icons.done_all), findsOneWidget, reason: reason);
        check();
        await stopApp(tester);
      }
    }
  }, variant: iphone);

  test('matches folded texts', () {
    ShoppingEntry entry(String text, [String? note]) => ShoppingEntry(
      ShoppingItemRow(
        id: 'i',
        itemText: text,
        quantity: 1000,
        unit: 'piece',
        note: note,
        status: 'open',
        addedBy: 'd',
        addedAt: 0,
        deleted: false,
      ),
      null,
    );
    expect(entry('Äpfel').matches('apfel'), isTrue);
    expect(entry('Brot', 'Süße Crème').matches('susse creme'), isTrue);
    // Not across both.
    expect(entry('Brot', 'hell').matches('brot hell'), isFalse);
    expect(entry('Brot').matches(''), isTrue);
  });
}
