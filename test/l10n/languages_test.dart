import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app.dart';
import 'package:food_storage_organizer/app/database_error_app.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/languages.dart';

const _german = [
  ['Einkauf', 'Die Einkaufsliste ist leer.'],
  ['Produkte', 'Es gibt noch keine Produkte.'],
  ['Haushalt', 'Verbindung', 'Automatisch', 'App-Version'],
  ['Diagnose', 'Dieses Gerät', 'Geräte-ID', 'offline seit 17:42', 'läuft'],
];
const _english = [
  ['Shopping', 'The shopping list is empty.'],
  ['Products', 'There are no products yet.'],
  ['Household', 'Connection', 'Automatic', 'App version'],
  ['Diagnostics', 'This device', 'Device ID', 'offline since 5:42 PM'],
];

void main() {
  late Harness h;

  Future<void> startApp(WidgetTester tester, List<String> languages) async {
    h = Harness();
    useLanguages(tester, languages);
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      FoodStorageApp(controller: h.controller, settings: h.settings),
    );
    await tester.pumpAndSettle();
    h.service.emit!(const SearchStarted());
    h.service.emit!(seen(ownTxt, resolved: false));
    h.service.emit!(seen(txt()));
    h.service.emit!(ServiceLost(txt().serviceName));
    await tester.pump();
  }

  Future<void> stopApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
    await tester.pump(const Duration(milliseconds: 200));
  }

  /// Opens page after page by its title and looks for the other texts.
  Future<void> expectPages(
    WidgetTester tester,
    List<List<String>> pages,
  ) async {
    for (final [title, ...texts] in pages) {
      await tester.tap(find.text(title).last);
      await tester.pumpAndSettle();
      final shown = [
        for (final text in tester.widgetList<Text>(find.byType(Text)))
          // English times have a narrow space before AM and PM.
          text.data?.replaceAll('\u202f', ' '),
      ];
      expect(shown, containsAll([title, ...texts]));
    }
  }

  for (final (languages, pages, back) in [
    (['de'], _german, 'Zurück'),
    (['en'], _english, 'Back'),
    // Not supported: German.
    (['fr'], _german, 'Zurück'),
    // The next preferred language counts.
    (['fr', 'en'], _english, 'Back'),
  ]) {
    testWidgets('main pages with $languages', (tester) async {
      await startApp(tester, languages);
      await expectPages(tester, pages);
      // A text of material_ui.
      expect(find.byTooltip(back), findsOneWidget);
      // The event log stays German.
      expect(find.textContaining('Suche wird gestartet'), findsOneWidget);
      await stopApp(tester);
    });
  }

  testWidgets('follows the 24-hour setting and a change of the language', (
    tester,
  ) async {
    tester.platformDispatcher.alwaysUse24HourFormatTestValue = true;
    addTearDown(tester.platformDispatcher.clearAlwaysUse24HourTestValue);
    await startApp(tester, ['en']);
    for (final page in ['Household', 'Diagnostics']) {
      await tester.tap(find.text(page));
      await tester.pumpAndSettle();
    }
    expect(find.text('offline since 17:42'), findsOneWidget);
    useLanguages(tester, ['de']);
    await tester.pumpAndSettle();
    expect(find.text('offline seit 17:42'), findsOneWidget);
    await stopApp(tester);
  });

  for (final (language, title, details) in [
    (
      'de',
      'Die Datenbank lässt sich nicht öffnen.',
      'Datenbankversion 2 wird nicht unterstützt (erwartet: 1)',
    ),
    (
      'en',
      'The database cannot be opened.',
      'Database version 2 is not supported (expected: 1)',
    ),
  ]) {
    testWidgets('error page in $language', (tester) async {
      useLanguages(tester, [language]);
      await tester.pumpWidget(
        const DatabaseErrorApp(error: UnsupportedSchemaException(2, 1)),
      );
      expect(find.text(title), findsOneWidget);
      expect(find.text(details), findsOneWidget);
    });
  }
}
