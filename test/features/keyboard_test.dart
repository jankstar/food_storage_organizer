import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/repositories/product.dart';
import 'package:food_storage_organizer/features/shopping/shopping_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/languages.dart';

const _input = 'Was brauchst du?';

void main() {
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
    List<String> texts = const [],
    List<ProductDraft> products = const [],
    String language = 'de',
  }) async {
    h = Harness();
    useLanguages(tester, [language]);
    tester.view.physicalSize = const Size(393, 852);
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
        ? const FakeViewPadding(bottom: 336)
        : FakeViewPadding.zero;
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text).last);

  Finder field(String label) => find.widgetWithText(TextField, label);

  Future<void> type(WidgetTester tester, String text) async {
    tester.testTextInput.enterText(text);
    await settle(tester);
  }

  Future<void> done(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
  }

  /// Opens the keyboard for the field.
  Future<void> open(WidgetTester tester, String label) async {
    await tap(tester, field(label));
    expect(tester.testTextInput.isVisible, isTrue);
  }

  String text(WidgetTester tester, String label) =>
      tester.widget<TextField>(field(label)).controller!.text;

  bool isOpen(WidgetTester tester) => tester.testTextInput.isVisible;

  testWidgets('a tap beside the field closes it, and its target reacts', (
    tester,
  ) async {
    await startApp(tester, texts: ['Brot']);
    await open(tester, _input);
    await type(tester, 'xyz');
    await tapText(tester, 'Einkauf');
    expect(isOpen(tester), isFalse);
    expect(text(tester, _input), 'xyz');

    await open(tester, _input);
    // At once, by the same tap.
    await tap(tester, find.byType(Checkbox));
    expect(isOpen(tester), isFalse);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    expect(text(tester, _input), 'xyz');

    await open(tester, _input);
    await tapText(tester, 'Brot');
    expect(find.text('Einzelheiten'), findsOneWidget);
    expect(isOpen(tester), isFalse);
    // Does not come back with the page.
    await tap(tester, find.byTooltip('Zurück'));
    expect(isOpen(tester), isFalse);

    // The button at the bottom moves when the keyboard closes.
    await open(tester, _input);
    await tapText(tester, 'Einkauf abschließen');
    expect(isOpen(tester), isFalse);
    expect(find.byType(ShoppingTile), findsNothing);
    await stopApp(tester);
  }, variant: iphone);

  testWidgets('stays open until the end of the tap', (tester) async {
    await startApp(tester);
    await open(tester, _input);
    final touch = await tester.startGesture(
      tester.getCenter(find.text('Die Einkaufsliste ist leer.')),
    );
    await tester.pump();
    expect(isOpen(tester), isTrue);
    await touch.up();
    await settle(tester);
    expect(isOpen(tester), isFalse);
    await stopApp(tester);
  }, variant: iphone);

  testWidgets('a drag closes it, also without anything to scroll', (
    tester,
  ) async {
    await startApp(tester);
    Future<void> check(Finder target) async {
      await open(tester, _input);
      await type(tester, 'xyz');
      final touch = await tester.startGesture(tester.getCenter(target));
      for (var i = 0; i < 5; i++) {
        await touch.moveBy(const Offset(0, 10));
        await tester.pump();
      }
      // Already while dragging.
      expect(isOpen(tester), isFalse);
      await touch.up();
      await settle(tester);
      expect(text(tester, _input), 'xyz');
    }

    await check(find.text('Die Einkaufsliste ist leer.'));
    await wait(tester, h.shopping.addText('Brot'));
    await tester.pumpAndSettle();
    await check(find.text('Brot'));
    for (var i = 0; i < 40; i++) {
      await wait(tester, h.shopping.addText('Eintrag $i'));
    }
    await tester.pumpAndSettle();
    await check(find.byType(ShoppingTile).at(2));
    await stopApp(tester);
  }, variant: iphone);

  testWidgets('dragging the suggestions closes it, too', (tester) async {
    await startApp(tester, products: const [ProductDraft(name: 'Reis')]);
    await open(tester, _input);
    await type(tester, 'rei');
    await tester.drag(find.text('Reis'), const Offset(0, 60));
    await settle(tester);
    expect(isOpen(tester), isFalse);
    expect(text(tester, _input), 'rei');
    expect(find.text('Reis'), findsOneWidget);
    await stopApp(tester);
  }, variant: iphone);

  testWidgets('swiping still works', (tester) async {
    await startApp(tester, texts: ['Brot', 'Salz']);
    await open(tester, _input);
    await tester.drag(find.text('Brot'), const Offset(380, 0));
    await settle(tester);
    expect(find.text('Im Wagen'), findsOneWidget);
    expect(isOpen(tester), isFalse);
    await open(tester, _input);
    await tester.drag(find.text('Salz'), const Offset(-380, 0));
    await settle(tester);
    expect(find.widgetWithText(ShoppingTile, 'Salz'), findsNothing);
    expect(isOpen(tester), isFalse);
    await stopApp(tester);
  }, variant: iphone);

  testWidgets('button in the field, only while the keyboard is visible', (
    tester,
  ) async {
    for (final (language, label, tooltip) in [
      ('de', _input, 'Tastatur schließen'),
      ('en', 'What do you need?', 'Hide keyboard'),
    ]) {
      await startApp(tester, language: language);
      expect(find.byTooltip(tooltip), findsNothing);
      await open(tester, label);
      await type(tester, 'Brot');
      expect(find.byIcon(Icons.keyboard_hide), findsOneWidget);
      await tap(tester, find.byTooltip(tooltip));
      expect(isOpen(tester), isFalse);
      expect(find.byTooltip(tooltip), findsNothing);
      expect(text(tester, label), 'Brot');
      await open(tester, label);
      expect(find.byTooltip(tooltip), findsOneWidget);
      await tap(tester, find.byTooltip(tooltip));
      await stopApp(tester);
    }
  }, variant: iphone);

  testWidgets('"Done" adds and goes on, or closes an empty field', (
    tester,
  ) async {
    await startApp(tester, products: const [ProductDraft(name: 'Äpfel')]);
    await open(tester, _input);
    tester.testTextInput.log.clear();
    for (final name in ['Brot', 'Salz', 'Mehl']) {
      await type(tester, name);
      await done(tester);
      expect(isOpen(tester), isTrue);
      expect(text(tester, _input), '');
    }
    // The buttons of the field and the suggestions belong to it.
    await type(tester, 'Reis');
    await tap(tester, find.byTooltip('Hinzufügen'));
    expect(isOpen(tester), isTrue);
    await type(tester, 'apf');
    await tapText(tester, 'Äpfel');
    expect(isOpen(tester), isTrue);
    expect(find.widgetWithText(Badge, '5'), findsOneWidget);
    // Not even for a moment.
    expect(
      tester.testTextInput.log.map((call) => call.method),
      isNot(contains('TextInput.hide')),
    );

    await done(tester);
    expect(isOpen(tester), isFalse);
    await open(tester, _input);
    await type(tester, '  ');
    await done(tester);
    expect(isOpen(tester), isFalse);
    expect(text(tester, _input), '  ');
    expect(find.widgetWithText(Badge, '5'), findsOneWidget);
    await stopApp(tester);
  }, variant: iphone);

  testWidgets(
    '"Done" in the scanner',
    (tester) async {
      await startApp(
        tester,
        products: const [
          ProductDraft(name: 'Reis', eans: {'4006381333931'}),
        ],
      );
      await tap(tester, find.byTooltip('Scannen'));
      final isIphone = defaultTargetPlatform == TargetPlatform.iOS;
      const label = 'EAN eintippen';
      bool hasFocus() =>
          tester.widget<TextField>(field(label)).focusNode!.hasFocus;
      for (final empty in ['', '  ']) {
        await tap(tester, field(label));
        await type(tester, empty);
        await done(tester);
        expect(hasFocus(), !isIphone);
        expect(text(tester, label), empty);
        // The Mac says what is missing, as before.
        expect(
          find.text('Bitte eine EAN eingeben.'),
          isIphone ? findsNothing : findsOneWidget,
        );
      }
      // A wrong one can be corrected, a right one is used.
      await tap(tester, field(label));
      await type(tester, '4006381333932');
      await done(tester);
      expect(hasFocus(), isTrue);
      expect(
        find.textContaining('Die Prüfziffer stimmt nicht'),
        findsOneWidget,
      );
      await type(tester, '4006381333931');
      await done(tester);
      expect(text(tester, label), '');
      expect(find.textContaining('„Reis“ hinzugefügt'), findsOneWidget);
      await stopApp(tester);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets('the scanner opens without the keyboard', (tester) async {
    await startApp(tester);
    Future<void> scan() async {
      await tap(tester, find.byTooltip('Scannen').last);
      expect(find.text('Halte den Barcode vor die Kamera.'), findsOneWidget);
      expect(isOpen(tester), isFalse);
      expect(find.byIcon(Icons.keyboard_hide), findsNothing);
    }

    await open(tester, _input);
    await scan();
    await tap(tester, find.byTooltip('Zurück'));
    await tapText(tester, 'Produkte');
    await open(tester, 'Name oder EAN suchen');
    await scan();
    await tap(tester, find.byTooltip('Zurück'));
    await tap(tester, find.byTooltip('Neues Produkt'));
    await tester.ensureVisible(field('EAN'));
    await tester.pumpAndSettle();
    await open(tester, 'EAN');
    // Its button lies in the field.
    await scan();
    await stopApp(tester);
  }, variant: iphone);

  testWidgets('numbers in the product form and in the details', (tester) async {
    await startApp(tester, texts: ['Brot']);
    Future<void> check(String label, String other, String beside) async {
      await tester.ensureVisible(field(label));
      await open(tester, label);
      await type(tester, '3');
      // From field to field without closing.
      tester.testTextInput.log.clear();
      await tester.ensureVisible(field(other));
      await tester.pumpAndSettle();
      await tap(tester, field(other));
      await tester.ensureVisible(field(label));
      await tester.pumpAndSettle();
      await tap(tester, field(label));
      expect(isOpen(tester), isTrue);
      expect(
        tester.testTextInput.log.map((call) => call.method),
        isNot(contains('TextInput.hide')),
      );

      await tapText(tester, beside);
      expect(isOpen(tester), isFalse, reason: 'tap $label');
      expect(text(tester, label), '3');
      // Also a drag that begins on a field.
      await tester.ensureVisible(field(label));
      await tester.pumpAndSettle();
      await open(tester, label);
      await tester.drag(field(label), const Offset(0, 60));
      await settle(tester);
      expect(isOpen(tester), isFalse, reason: 'drag $label');
      expect(text(tester, label), '3');
    }

    await tapText(tester, 'Brot');
    await check('Menge', 'Notiz', 'Einzelheiten');
    await tapText(tester, 'Speichern');
    expect(find.text('3 × Stück'), findsOneWidget);

    await tapText(tester, 'Produkte');
    await tap(tester, find.byTooltip('Neues Produkt'));
    await type(tester, 'Reis');
    await check('Inhalt je Packung', 'Name', 'Neues Produkt');
    await check('EAN', 'Inhalt je Packung', 'Neues Produkt');
    await check('Mindestbestand', 'Höchstbestand', 'Neues Produkt');
    await stopApp(tester);
  }, variant: iphone);

  testWidgets('search: clearing belongs to the field', (tester) async {
    await startApp(tester, products: const [ProductDraft(name: 'Reis')]);
    await tapText(tester, 'Produkte');
    await open(tester, 'Name oder EAN suchen');
    await type(tester, 'rei');
    await tap(tester, find.byTooltip('Suche leeren'));
    expect(isOpen(tester), isTrue);
    await tapText(tester, 'Reis');
    expect(find.text('Produkt bearbeiten'), findsOneWidget);
    expect(isOpen(tester), isFalse);
    await stopApp(tester);
  }, variant: iphone);

  testWidgets('nothing changes on the Mac', (tester) async {
    await startApp(tester, texts: ['Brot']);
    bool hasFocus() =>
        tester.widget<TextField>(field(_input)).focusNode!.hasFocus;
    await tap(tester, field(_input));
    expect(find.byIcon(Icons.keyboard_hide), findsNothing);
    // An empty field keeps the focus.
    await done(tester);
    expect(hasFocus(), isTrue);
    await type(tester, 'xyz');
    // Even if the system reports an inset.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.keyboard_hide), findsNothing);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();

    // Scrolling with the trackpad.
    final center = tester.getCenter(find.text('Brot'));
    final trackpad = TestPointer(7, PointerDeviceKind.trackpad);
    await tester.sendEventToBinding(trackpad.panZoomStart(center));
    await tester.sendEventToBinding(
      trackpad.panZoomUpdate(center, pan: const Offset(0, 60)),
    );
    await tester.sendEventToBinding(trackpad.panZoomEnd());
    await tester.pumpAndSettle();
    expect(hasFocus(), isTrue);

    // As before, a click takes the focus when the button goes down.
    final mouse = await tester.startGesture(
      tester.getCenter(find.text('Einkauf').first),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(hasFocus(), isFalse);
    await mouse.up();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(hasFocus(), isTrue);
    expect(text(tester, _input), 'xyz');
    await stopApp(tester);
  }, variant: mac);
}
