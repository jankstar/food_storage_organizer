import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/data/repositories/product_usage.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/languages.dart';

const _ean = '4006381333931';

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
    for (var i = 0; i < 100 && !isDone; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(isDone, isTrue);
    return future;
  }

  Future<void> startApp(
    WidgetTester tester, {
    List<ProductDraft> drafts = const [],
    String language = 'de',
  }) async {
    h = Harness();
    useLanguages(tester, [language]);
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final draft in drafts) {
      await wait(tester, h.products.create(draft));
    }
    await tester.pumpWidget(h.app);
    await tester.pumpAndSettle();
    await tester.tap(find.text(language == 'de' ? 'Produkte' : 'Products'));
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

  /// Chooses from the open menu, which shows only a part of a long list.
  Future<void> pick(WidgetTester tester, String label) async {
    final menu = find.byType(Scrollable).last;
    final item = find.descendant(of: menu, matching: find.text(label));
    tester.state<ScrollableState>(menu).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(item, 100, scrollable: menu);
    await tester.pumpAndSettle();
    await tap(tester, item);
  }

  Future<void> choose(WidgetTester tester, String label, String item) async {
    await tap(
      tester,
      find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate(
          (widget) => widget is DropdownButtonFormField,
        ),
      ),
    );
    await pick(tester, item);
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool withMeta = true,
  }) async {
    if (withMeta) await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(key);
    if (withMeta) await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
  }

  /// Products that are not deleted.
  Future<List<ProductRow>> stored(WidgetTester tester) => wait(
    tester,
    (h.database.select(
      h.database.products,
    )..where((p) => p.deleted.equals(false))).get(),
  );

  Future<ProductDraft> storedDraft(WidgetTester tester, String name) async {
    final products = await stored(tester);
    final id = products.singleWhere((product) => product.name == name).id;
    final draft = await wait(tester, h.products.load(id));
    return draft!;
  }

  testWidgets('creates a product with all fields and edits it', (tester) async {
    await startApp(tester);
    expect(find.text('Es gibt noch keine Produkte.'), findsOneWidget);
    await tap(tester, find.byTooltip('Neues Produkt'));
    await enter(tester, 'Name', ' Basmati  Reis');
    await choose(tester, 'Kategorie', 'Mehl/Reis/Hülsenfrüchte');
    await choose(tester, 'Einheit', 'Tüte');
    await enter(tester, 'Inhalt je Packung', '0,5');
    await choose(tester, 'Einheit der Packung', 'Kilogramm');
    await enter(tester, 'EAN', _ean);
    await tap(tester, find.byTooltip('EAN hinzufügen'));
    expect(find.byTooltip('EAN $_ean entfernen'), findsOneWidget);
    // Typed, but not added.
    await enter(tester, 'EAN', '036000291452');
    await enter(tester, 'Mindestbestand', '2.5');
    await choose(tester, 'Standard-Lagerort', 'Keller');
    await tapText(tester, 'Speichern');

    expect(find.text('Basmati Reis'), findsOneWidget);
    expect(find.text('Mehl/Reis/Hülsenfrüchte'), findsWidgets);
    final draft = await storedDraft(tester, 'Basmati Reis');
    expect(draft.category, 'food_staples');
    expect(draft.unit, 'bag');
    expect(draft.packageQuantity, 500);
    expect(draft.packageUnit, 'kg');
    expect(draft.eans, {_ean, '0036000291452'});
    expect(draft.minStock, 2500);
    expect(draft.defaultLocationId, endsWith('0001'));

    await tapText(tester, 'Basmati Reis');
    expect(find.text('Produkt bearbeiten'), findsOneWidget);
    expect(find.widgetWithText(TextField, '2,5'), findsOneWidget);
    // Hidden without storage, but kept.
    await tapText(tester, 'Lagerhaltung');
    expect(find.text('Mindestbestand'), findsNothing);
    expect(find.text('Standard-Lagerort'), findsNothing);
    await tap(tester, find.byTooltip('EAN $_ean entfernen'));
    await tapText(tester, 'Speichern');
    final edited = await storedDraft(tester, 'Basmati Reis');
    expect(edited.isStocked, isFalse);
    expect(edited.minStock, 2500);
    expect(edited.defaultLocationId, draft.defaultLocationId);
    expect(edited.eans, {'0036000291452'});
    await stopApp(tester);
  }, variant: both);

  testWidgets('searches and filters', (tester) async {
    await startApp(
      tester,
      drafts: const [
        ProductDraft(name: 'Äpfel', category: 'food_produce', eans: {_ean}),
        ProductDraft(name: 'Seife', category: 'care_cosmetics'),
        ProductDraft(name: 'Grille', category: 'food_insects'),
      ],
    );
    expect(
      find.widgetWithText(ListTile, 'Unbekannte Kategorie'),
      findsOneWidget,
    );
    await enter(tester, 'Name oder EAN suchen', 'apfel');
    expect(find.text('Äpfel'), findsOneWidget);
    expect(find.text('Seife'), findsNothing);
    await enter(tester, 'Name oder EAN suchen', 'xyz');
    expect(find.text('Kein passendes Produkt gefunden.'), findsOneWidget);
    await tap(tester, find.byTooltip('Suche leeren'));
    expect(find.text('Seife'), findsOneWidget);

    await choose(tester, 'Kategorie', 'Kosmetik/Körperpflege');
    expect(find.text('Seife'), findsOneWidget);
    expect(find.text('Äpfel'), findsNothing);
    await stopApp(tester);
  });

  testWidgets('new categories in form and filter', (tester) async {
    for (final (language, form, save, area, label, bakery) in [
      (
        'de',
        'Neues Produkt',
        'Speichern',
        'Kategorie',
        'Tiefkühlprodukte/Eis',
        'Brot/Backwaren',
      ),
      (
        'en',
        'New product',
        'Save',
        'Category',
        'Frozen food/ice cream',
        'Bread/bakery',
      ),
    ]) {
      await startApp(
        tester,
        language: language,
        drafts: const [
          ProductDraft(name: 'Toast', category: 'food_bakery'),
          ProductDraft(name: 'Reis', category: 'food_staples'),
        ],
      );
      await tap(tester, find.byTooltip(form));
      await enter(tester, 'Name', 'Pizza');
      await choose(tester, area, label);
      await tapText(tester, save);
      expect((await storedDraft(tester, 'Pizza')).category, 'food_frozen');

      await choose(tester, area, label);
      expect(find.text('Pizza'), findsOneWidget);
      expect(find.text('Toast'), findsNothing);
      await choose(tester, area, bakery);
      expect(find.text('Toast'), findsOneWidget);
      expect(find.text('Pizza'), findsNothing);
      expect(find.text('Reis'), findsNothing);
      await stopApp(tester);
    }
  }, variant: both);

  testWidgets('editing keeps existing and unknown categories', (tester) async {
    await startApp(
      tester,
      drafts: const [
        ProductDraft(name: 'Reis', category: 'food_staples'),
        ProductDraft(name: 'Seife', category: 'home_cleaning'),
        ProductDraft(name: 'Grille', category: 'food_insects'),
      ],
    );
    for (final (name, label, code) in [
      ('Reis', 'Mehl/Reis/Hülsenfrüchte', 'food_staples'),
      ('Seife', 'Reinigung/Waschmittel/Haushaltspapier', 'home_cleaning'),
      ('Grille', 'Unbekannte Kategorie', 'food_insects'),
    ]) {
      await tapText(tester, name);
      expect(find.text(label), findsOneWidget);
      await enter(tester, 'Name', '$name neu');
      await tapText(tester, 'Speichern');
      expect((await storedDraft(tester, '$name neu')).category, code);
      expect(find.widgetWithText(ListTile, label), findsOneWidget);
    }
    await stopApp(tester);
  });

  testWidgets('filters unknown, unsorted and no category', (tester) async {
    for (final (language, area, labels) in [
      (
        'de',
        'Kategorie',
        ['Sonstiges/Unsortiert', 'Unbekannte Kategorie', 'Ohne Kategorie'],
      ),
      (
        'en',
        'Category',
        ['Miscellaneous/unsorted', 'Unknown category', 'No category'],
      ),
    ]) {
      const names = ['Kram', 'Grille', 'Ding'];
      await startApp(
        tester,
        language: language,
        drafts: const [
          ProductDraft(name: 'Kram', category: 'other_misc'),
          ProductDraft(name: 'Grille', category: 'food_insects'),
          ProductDraft(name: 'Ding'),
        ],
      );
      for (final (index, label) in labels.indexed) {
        await choose(tester, area, label);
        expect(find.widgetWithText(ListTile, label), findsOneWidget);
        for (final name in names) {
          expect(
            find.text(name),
            name == names[index] ? findsOneWidget : findsNothing,
            reason: '$label $name',
          );
        }
      }
      await stopApp(tester);
    }
  }, variant: both);

  testWidgets('long categories fit with large text', (tester) async {
    // The longest one.
    const label = 'Reinigung/Waschmittel/Haushaltspapier';
    Finder dropdown() => find.ancestor(
      of: find.text('Kategorie'),
      matching: find.byWidgetPredicate((w) => w is DropdownButtonFormField),
    );

    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // The smallest iPhone, and the largest text of iOS.
    for (final scale in [1.0, 2.0, 3.1]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await startApp(
        tester,
        drafts: const [ProductDraft(name: 'Pizza', category: 'home_cleaning')],
      );
      tester.view.physicalSize = const Size(320, 568);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'list $scale');
      expect(tester.getSize(dropdown()).width, 320 - 2 * 16);
      expect(
        tester.getTopLeft(find.byType(FilterChip)).dy,
        greaterThan(tester.getBottomLeft(dropdown()).dy),
      );
      // Above the keyboard.
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'keyboard $scale');
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tap(tester, dropdown());
      expect(tester.takeException(), isNull, reason: 'filter menu $scale');
      await pick(tester, label);
      expect(
        find.descendant(of: dropdown(), matching: find.text(label)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull, reason: 'filter $scale');
      if (scale > 2) {
        // "Speichern" alone is wider than the page in the square test font.
        await stopApp(tester);
        continue;
      }
      await tapText(tester, 'Pizza');
      expect(find.text('Produkt bearbeiten'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'form $scale');
      await tester.ensureVisible(dropdown());
      await tester.pumpAndSettle();
      await tap(tester, dropdown());
      expect(find.text(label), findsWidgets);
      expect(tester.takeException(), isNull, reason: 'menu $scale');
      await stopApp(tester);
    }
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('reports errors at the field', (tester) async {
    await startApp(tester);
    await tap(tester, find.byTooltip('Neues Produkt'));
    await enter(tester, 'Inhalt je Packung', '1,2345');
    await choose(tester, 'Einheit der Packung', 'Keine Angabe');
    await enter(tester, 'Mindestbestand', '-1');
    await tapText(tester, 'Speichern');
    expect(find.text('Bitte einen Namen eingeben.'), findsOneWidget);
    expect(find.text('Höchstens drei Nachkommastellen.'), findsOneWidget);
    expect(find.text('Bitte eine Einheit wählen.'), findsOneWidget);
    expect(find.text('Die Menge darf nicht negativ sein.'), findsOneWidget);
    expect(await stored(tester), isEmpty);

    await enter(tester, 'Name', 'x' * 121);
    await enter(tester, 'Inhalt je Packung', '');
    await enter(tester, 'Mindestbestand', '');
    await tapText(tester, 'Speichern');
    expect(find.text('Höchstens 120 Zeichen.'), findsOneWidget);
    await enter(tester, 'Name', 'Reis');

    await enter(tester, 'EAN', '4006381333932');
    await tapText(tester, 'Speichern');
    expect(find.textContaining('Die Prüfziffer stimmt nicht'), findsOneWidget);
    expect(await stored(tester), isEmpty);
    await enter(tester, 'EAN', '');
    expect(find.textContaining('Die Prüfziffer stimmt nicht'), findsNothing);
    await tapText(tester, 'Speichern');
    expect(await stored(tester), hasLength(1));
    await stopApp(tester);
  });

  testWidgets('asks before discarding changes', (tester) async {
    await startApp(tester, drafts: const [ProductDraft(name: 'Reis')]);
    await tapText(tester, 'Reis');
    // Nothing changed, nothing asked.
    await tap(tester, find.byTooltip('Zurück'));
    expect(find.text('Produkt bearbeiten'), findsNothing);

    await tapText(tester, 'Reis');
    await enter(tester, 'Name', 'Mehl');
    await tap(tester, find.byTooltip('Zurück'));
    expect(find.text('Änderungen verwerfen?'), findsOneWidget);
    await tapText(tester, 'Weiter bearbeiten');
    expect(find.widgetWithText(TextField, 'Mehl'), findsOneWidget);
    // Selecting the area again leaves the page, too.
    await tapText(tester, 'Produkte');
    expect(find.text('Änderungen verwerfen?'), findsOneWidget);
    await tapText(tester, 'Verwerfen');
    expect(find.text('Produkt bearbeiten'), findsNothing);
    expect(find.text('Reis'), findsOneWidget);
    await stopApp(tester);
  }, variant: both);

  testWidgets('asks about an existing name', (tester) async {
    await startApp(tester, drafts: const [ProductDraft(name: 'Reis')]);
    await tap(tester, find.byTooltip('Neues Produkt'));
    await enter(tester, 'Name', 'REIS');
    await tapText(tester, 'Speichern');
    expect(find.text('Produkt schon vorhanden'), findsOneWidget);
    await tapText(tester, 'Abbrechen');
    expect(find.widgetWithText(TextField, 'REIS'), findsOneWidget);
    await tapText(tester, 'Speichern');
    await tapText(tester, 'Vorhandenes verwenden');
    expect(find.text('Produkt bearbeiten'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Reis'), findsOneWidget);
    await tap(tester, find.byTooltip('Zurück'));
    expect(await stored(tester), hasLength(1));

    await tap(tester, find.byTooltip('Neues Produkt'));
    await enter(tester, 'Name', 'REIS');
    await tapText(tester, 'Speichern');
    await tapText(tester, 'Trotzdem anlegen');
    expect(await stored(tester), hasLength(2));
    await stopApp(tester);
  });

  testWidgets('asks when renaming to an existing name', (tester) async {
    await startApp(
      tester,
      drafts: const [
        ProductDraft(name: 'Reis', minStock: 1000),
        ProductDraft(name: 'Mehl'),
      ],
    );
    await tapText(tester, 'Mehl');
    await enter(tester, 'Name', 'reis');
    await tapText(tester, 'Speichern');
    expect(find.text('Produkt schon vorhanden'), findsOneWidget);
    await tapText(tester, 'Vorhandenes öffnen');
    expect(find.widgetWithText(TextField, 'Reis'), findsOneWidget);
    expect(find.widgetWithText(TextField, '1'), findsOneWidget);
    // No question without a new name.
    await enter(tester, 'Mindestbestand', '2');
    await tapText(tester, 'Speichern');
    expect(find.text('Produkt bearbeiten'), findsNothing);
    expect(find.text('Mehl'), findsOneWidget);

    await tapText(tester, 'Mehl');
    await enter(tester, 'Name', 'reis');
    await tapText(tester, 'Speichern');
    await tapText(tester, 'Namen trotzdem verwenden');
    expect(find.text('Produkt bearbeiten'), findsNothing);
    expect((await stored(tester)).map((p) => p.name).toSet(), {'Reis', 'reis'});
    await stopApp(tester);
  });

  testWidgets('restores a deleted product or creates a new one', (
    tester,
  ) async {
    await startApp(
      tester,
      drafts: const [ProductDraft(name: 'Reis', minStock: 1500)],
    );
    final id = (await stored(tester)).single.id;
    Future<void> createAgain() async {
      await wait(tester, h.products.delete(id));
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Neues Produkt'));
      await enter(tester, 'Name', 'reis');
      await enter(tester, 'Mindestbestand', '7');
      await tapText(tester, 'Speichern');
      expect(find.text('Gelöschtes Produkt vorhanden'), findsOneWidget);
      expect(
        find.textContaining('Eingaben werden nicht übernommen'),
        findsOneWidget,
      );
    }

    await createAgain();
    await tapText(tester, 'Abbrechen');
    expect(find.widgetWithText(TextField, 'reis'), findsOneWidget);
    expect(await stored(tester), isEmpty);
    await tapText(tester, 'Speichern');
    await tapText(tester, 'Wiederherstellen');
    expect(find.text('Produkt bearbeiten'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Reis'), findsOneWidget);
    expect(find.widgetWithText(TextField, '1,5'), findsOneWidget);
    expect((await stored(tester)).single.id, id);
    await tap(tester, find.byTooltip('Zurück'));
    expect(find.text('Reis'), findsOneWidget);

    await createAgain();
    await tapText(tester, 'Neu anlegen');
    final product = (await stored(tester)).single;
    expect(product.id, isNot(id));
    expect(product.name, 'reis');
    expect(product.minStock, 7000);
    await stopApp(tester);
  });

  testWidgets('a new package holds 1.0 pieces, which is optional', (
    tester,
  ) async {
    await startApp(tester);
    await tap(tester, find.byTooltip('Neues Produkt'));
    expect(find.widgetWithText(TextField, '1,0'), findsOneWidget);
    // The default is no input that could get lost.
    await tap(tester, find.byTooltip('Zurück'));
    expect(find.text('Neues Produkt'), findsNothing);

    await tap(tester, find.byTooltip('Neues Produkt'));
    await enter(tester, 'Name', 'Reis');
    await tapText(tester, 'Speichern');
    final product = (await stored(tester)).single;
    expect(product.packageQuantity, 1000);
    expect(product.packageUnit, 'piece');

    await tapText(tester, 'Reis');
    await enter(tester, 'Inhalt je Packung', '');
    await tapText(tester, 'Speichern');
    expect((await stored(tester)).single.packageQuantity, isNull);
    // The default does not come back.
    await tapText(tester, 'Reis');
    expect(find.widgetWithText(TextField, '1,0'), findsNothing);
    await tap(tester, find.byTooltip('Zurück'));

    await tap(tester, find.byTooltip('Neues Produkt'));
    await enter(tester, 'Name', 'Mehl');
    await enter(tester, 'Inhalt je Packung', '');
    await tapText(tester, 'Speichern');
    expect(await stored(tester), hasLength(2));
    await stopApp(tester);
  });

  testWidgets('the suggested package depends on the unit', (tester) async {
    String? package() => tester
        .widget<TextField>(find.widgetWithText(TextField, 'Inhalt je Packung'))
        .controller!
        .text;
    await startApp(tester);
    await tap(tester, find.byTooltip('Neues Produkt'));
    expect(package(), '1,0');
    // Only the storage location.
    expect(find.text('Keine Angabe'), findsOneWidget);
    await choose(tester, 'Einheit', 'Gramm');
    expect(package(), '');
    // The unit of the package, too.
    expect(find.text('Keine Angabe'), findsNWidgets(2));
    await choose(tester, 'Einheit', 'Kilogramm');
    expect(package(), '1,0');
    // As unit of the product, of the package and of both stocks.
    expect(find.text('Kilogramm'), findsNWidgets(4));
    expect(find.text('Keine Angabe'), findsOneWidget);
    await choose(tester, 'Einheit', 'Stück');
    expect(package(), '1,0');

    // Input of the user stays.
    await choose(tester, 'Einheit', 'Tüte');
    await enter(tester, 'Inhalt je Packung', '500');
    await choose(tester, 'Einheit der Packung', 'Gramm');
    await choose(tester, 'Einheit', 'Stück');
    expect(package(), '500');
    await choose(tester, 'Einheit', 'Tüte');

    await enter(tester, 'Name', 'Reis');
    await tapText(tester, 'Speichern');
    final product = (await stored(tester)).single;
    expect(product.unit, 'bag');
    expect(product.packageQuantity, 500000);
    expect(product.packageUnit, 'g');

    // Not for existing products.
    await tapText(tester, 'Reis');
    await enter(tester, 'Inhalt je Packung', '');
    await choose(tester, 'Einheit der Packung', 'Keine Angabe');
    await choose(tester, 'Einheit', 'Stück');
    expect(package(), '');
    await stopApp(tester);
  });

  testWidgets('a box with six pieces', (tester) async {
    TextEditingController package() =>
        tester.widget<TextField>(field('Inhalt je Packung')).controller!;
    await startApp(tester);
    await tap(tester, find.byTooltip('Neues Produkt'));
    await enter(tester, 'Name', 'Eier');
    await choose(tester, 'Einheit', 'Gramm');
    expect(package().text, '');
    await choose(tester, 'Einheit', 'Schachtel');
    expect(package().text, '1,0');
    // As unit of the product, of the package and of both stocks.
    expect(find.text('Schachtel'), findsNWidgets(4));
    await enter(tester, 'Inhalt je Packung', '6');
    await choose(tester, 'Einheit der Packung', 'Stück');
    await tapText(tester, 'Speichern');
    final draft = await storedDraft(tester, 'Eier');
    expect(draft.unit, 'box');
    expect((draft.packageQuantity, draft.packageUnit), (6000, 'piece'));

    await tapText(tester, 'Eier');
    expect(package().text, '6');
    expect(find.text('Stück'), findsOneWidget);
    expect(find.text('Schachtel'), findsNWidgets(3));
    await stopApp(tester);
  }, variant: both);

  testWidgets('minimum and maximum stock may be zero or empty', (tester) async {
    await startApp(tester);
    await tap(tester, find.byTooltip('Neues Produkt'));
    await enter(tester, 'Name', 'Reis');
    await enter(tester, 'Mindestbestand', '2');
    await enter(tester, 'Höchstbestand', '1,5');
    await tapText(tester, 'Speichern');
    expect(
      find.text('Darf nicht kleiner als der Mindestbestand sein.'),
      findsOneWidget,
    );
    expect(await stored(tester), isEmpty);
    for (final (min, max, minStock, maxStock) in [
      ('0', '1,5', 0, 1500),
      ('2', '2', 2000, 2000),
      ('2', '', 2000, null),
      ('', '3', null, 3000),
      ('0', '0', 0, 0),
      ('', '', null, null),
    ]) {
      await enter(tester, 'Mindestbestand', min);
      await enter(tester, 'Höchstbestand', max);
      await tapText(tester, 'Speichern');
      final product = (await stored(tester)).single;
      expect((product.minStock, product.maxStock), (minStock, maxStock));
      await tapText(tester, 'Reis');
    }
    // Hidden without storage, but kept.
    await enter(tester, 'Höchstbestand', '4');
    await tapText(tester, 'Lagerhaltung');
    expect(find.text('Höchstbestand'), findsNothing);
    await tapText(tester, 'Speichern');
    expect((await stored(tester)).single.maxStock, 4000);
    await stopApp(tester);
  });

  testWidgets('refuses ambiguous quantities at both fields', (tester) async {
    const message = 'Mehrdeutig. Bitte ohne Tausendertrennung eingeben.';
    await startApp(tester);
    await tap(tester, find.byTooltip('Neues Produkt'));
    await enter(tester, 'Name', 'Reis');
    await enter(tester, 'Inhalt je Packung', '1.000');
    await choose(tester, 'Einheit der Packung', 'Gramm');
    await enter(tester, 'Mindestbestand', '12.500');
    await tapText(tester, 'Speichern');
    expect(find.text(message), findsNWidgets(2));
    expect(await stored(tester), isEmpty);
    await enter(tester, 'Inhalt je Packung', '1000');
    await enter(tester, 'Mindestbestand', '0,125');
    await tapText(tester, 'Speichern');
    final product = (await stored(tester)).single;
    expect(product.packageQuantity, 1000000);
    expect(product.minStock, 125);
    await stopApp(tester);
  });

  testWidgets('opens the owner of an EAN or moves the EAN', (tester) async {
    await startApp(
      tester,
      drafts: const [
        ProductDraft(name: 'Reis', eans: {_ean}),
        ProductDraft(name: 'Mehl'),
      ],
    );
    await tapText(tester, 'Mehl');
    await enter(tester, 'EAN', _ean);
    await tap(tester, find.byTooltip('EAN hinzufügen'));
    expect(find.text('Die EAN $_ean gehört zu „Reis“.'), findsOneWidget);
    await tapText(tester, 'Öffnen');
    expect(find.widgetWithText(TextField, 'Reis'), findsOneWidget);
    await tap(tester, find.byTooltip('Zurück'));

    await tapText(tester, 'Mehl');
    await enter(tester, 'EAN', _ean);
    await tap(tester, find.byTooltip('EAN hinzufügen'));
    await tapText(tester, 'EAN umhängen');
    // Not before saving.
    expect((await storedDraft(tester, 'Reis')).eans, {_ean});
    await tapText(tester, 'Speichern');
    expect((await storedDraft(tester, 'Reis')).eans, isEmpty);
    expect((await storedDraft(tester, 'Mehl')).eans, {_ean});
    await stopApp(tester);
  });

  testWidgets('deletes, takes it back and restores', (tester) async {
    await startApp(tester, drafts: const [ProductDraft(name: 'Reis')]);
    await tapText(tester, 'Reis');
    await tapText(tester, 'Löschen');
    expect(find.text('„Reis“ gelöscht'), findsOneWidget);
    expect(await stored(tester), isEmpty);
    await tapText(tester, 'Rückgängig');
    expect(find.text('Reis'), findsOneWidget);

    await tapText(tester, 'Reis');
    await tapText(tester, 'Löschen');
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.text('Rückgängig'), findsNothing);
    await tapText(tester, 'Gelöschte');
    expect(find.text('Reis'), findsOneWidget);
    await tapText(tester, 'Wiederherstellen');
    expect(find.text('Es gibt keine gelöschten Produkte.'), findsOneWidget);
    expect(await stored(tester), hasLength(1));
    await stopApp(tester);
  }, variant: both);

  testWidgets('says where a product is in use', (tester) async {
    await startApp(tester, drafts: const [ProductDraft(name: 'Reis')]);
    h.usage.places[(await stored(tester)).single.id] = {
      ProductUsePlace.shoppingList,
      ProductUsePlace.storage,
    };
    await tapText(tester, 'Reis');
    await tapText(tester, 'Löschen');
    expect(find.textContaining('Einkaufsliste, Lager.'), findsOneWidget);
    await tapText(tester, 'OK');
    expect(find.text('Produkt bearbeiten'), findsOneWidget);
    expect(await stored(tester), hasLength(1));
    await stopApp(tester);
  });

  testWidgets('keyboard on the Mac', (tester) async {
    await startApp(tester);
    await press(tester, LogicalKeyboardKey.keyN);
    expect(find.text('Neues Produkt'), findsOneWidget);
    // The name has the focus.
    tester.testTextInput.enterText('Reis');
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.escape, withMeta: false);
    expect(find.text('Änderungen verwerfen?'), findsOneWidget);
    // Neither saves nor leaves behind the dialog. Escape closes the dialog.
    await press(tester, LogicalKeyboardKey.keyS);
    expect(await stored(tester), isEmpty);
    await press(tester, LogicalKeyboardKey.escape, withMeta: false);
    expect(find.text('Änderungen verwerfen?'), findsNothing);
    expect(find.text('Neues Produkt'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.keyS);
    expect(find.text('Neues Produkt'), findsNothing);
    expect(await stored(tester), hasLength(1));

    await tapText(tester, 'Reis');
    await press(tester, LogicalKeyboardKey.escape, withMeta: false);
    expect(find.text('Produkt bearbeiten'), findsNothing);

    // Only in the area of the products.
    await press(tester, LogicalKeyboardKey.digit1);
    await press(tester, LogicalKeyboardKey.keyN);
    await press(tester, LogicalKeyboardKey.digit2);
    expect(find.text('Neues Produkt'), findsNothing);
    await stopApp(tester);
  }, variant: mac);

  testWidgets('in English', (tester) async {
    await startApp(
      tester,
      language: 'en',
      drafts: const [
        ProductDraft(name: 'Rice', category: 'food_staples', minStock: 1500),
      ],
    );
    expect(find.text('Flour/rice/pulses'), findsOneWidget);
    await tapText(tester, 'Rice');
    expect(find.widgetWithText(TextField, '1.5'), findsOneWidget);
    await choose(tester, 'Default storage location', 'Fridge');
    await tapText(tester, 'Save');
    expect(
      (await storedDraft(tester, 'Rice')).defaultLocationId,
      endsWith('0003'),
    );
    await stopApp(tester);
  });

  testWidgets('large text and labels', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await startApp(
      tester,
      drafts: const [
        ProductDraft(name: 'Reis', eans: {_ean}),
      ],
    );
    tester.view.physicalSize = const Size(375, 667);
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tapText(tester, 'Reis');
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
    await stopApp(tester);
  });
}
