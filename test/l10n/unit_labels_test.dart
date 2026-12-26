import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/core/unit.dart';
import 'package:food_storage_organizer/data/db/app_database.dart';
import 'package:food_storage_organizer/data/repositories/shopping_item.dart';
import 'package:food_storage_organizer/l10n/app_localizations.dart';
import 'package:food_storage_organizer/l10n/value_labels.dart';

void main() {
  test('units are named in German and English', () {
    final german = lookupAppLocalizations(const Locale('de'));
    final english = lookupAppLocalizations(const Locale('en'));
    expect(
      [
        for (final unit in Unit.values)
          (unit.code, unit.label(german), unit.label(english)),
      ],
      const [
        ('piece', 'Stück', 'Piece'),
        ('l', 'Liter', 'Litre'),
        ('ml', 'Milliliter', 'Millilitre'),
        ('kg', 'Kilogramm', 'Kilogram'),
        ('g', 'Gramm', 'Gram'),
        ('bottle', 'Flasche', 'Bottle'),
        ('can', 'Dose', 'Can'),
        ('jar', 'Glas', 'Jar'),
        ('bag', 'Tüte', 'Bag'),
        ('box', 'Schachtel', 'Box'),
        ('net', 'Netz', 'Net bag'),
      ],
    );
  });

  test('contents of a package in singular and plural', () {
    String contents(Locale locale, int quantity, String unit) {
      // Another unit than the contents.
      final own = unit == 'box' ? 'bag' : 'box';
      final entry = ShoppingEntry(
        ShoppingItemRow(
          id: 'i',
          productId: 'p',
          quantity: 2000,
          unit: own,
          status: 'open',
          addedBy: 'd',
          addedAt: 0,
          deleted: false,
        ),
        ProductRow(
          id: 'p',
          name: 'x',
          searchText: 'x',
          unit: own,
          packageQuantity: quantity,
          packageUnit: unit,
          stocked: true,
          deleted: false,
        ),
      );
      final label = entryQuantityLabel(lookupAppLocalizations(locale), entry);
      return label.substring(label.indexOf('(') + 1, label.length - 1);
    }

    const german = Locale('de');
    const english = Locale('en');
    expect(
      [
        for (final unit in Unit.values)
          if (!isMeasure(unit.code))
            (
              unit.code,
              contents(german, 1000, unit.code),
              contents(english, 1500, unit.code),
              contents(german, 6000, unit.code),
              contents(english, 6000, unit.code),
            ),
      ],
      const [
        ('piece', '1 Stück', '1.5 Pieces', '6 Stück', '6 Pieces'),
        ('bottle', '1 Flasche', '1.5 Bottles', '6 Flaschen', '6 Bottles'),
        ('can', '1 Dose', '1.5 Cans', '6 Dosen', '6 Cans'),
        ('jar', '1 Glas', '1.5 Jars', '6 Gläser', '6 Jars'),
        ('bag', '1 Tüte', '1.5 Bags', '6 Tüten', '6 Bags'),
        ('box', '1 Schachtel', '1.5 Boxes', '6 Schachteln', '6 Boxes'),
        ('net', '1 Netz', '1.5 Net bags', '6 Netze', '6 Net bags'),
      ],
    );
    expect(contents(english, 1000, 'piece'), '1 Piece');
    expect(contents(german, 500, 'bottle'), '0,5 Flaschen');
    expect(contents(german, 750000, 'ml'), '750 ml');
    expect(contents(german, 6000, 'barrel'), '6 barrel');
  });
}
