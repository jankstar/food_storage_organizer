import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/core/category.dart';
import 'package:food_storage_organizer/core/category_style.dart';
import 'package:food_storage_organizer/core/ean.dart';
import 'package:food_storage_organizer/core/names.dart';
import 'package:food_storage_organizer/core/quantity.dart';
import 'package:food_storage_organizer/core/unit.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('quantity', () {
    test('comma, dot and up to three decimals', () {
      for (final (text, value) in [
        ('1,5', 1500),
        ('1.5', 1500),
        (' 2 ', 2000),
        ('0', 0),
        ('0,125', 125),
        ('0,001', 1),
        (',5', 500),
        ('5,', 5000),
        ('007', 7000),
        ('1,000', 1000),
        ('0.12', 120),
        ('999999999,999', 999999999999),
      ]) {
        expect(parseQuantity(text, 'de'), (
          value: value,
          error: null,
        ), reason: text);
      }
    });

    test('errors', () {
      for (final (text, error) in [
        ('', QuantityError.empty),
        ('  ', QuantityError.empty),
        ('1,2345', QuantityError.tooManyDecimals),
        ('1,0000', QuantityError.tooManyDecimals),
        ('-1', QuantityError.negative),
        ('−0,5', QuantityError.negative),
        ('abc', QuantityError.invalid),
        ('-', QuantityError.invalid),
        (',', QuantityError.invalid),
        ('1.0000', QuantityError.tooManyDecimals),
        ('-1.000', QuantityError.negative),
        ('1.000,5', QuantityError.invalid),
        ('1 000', QuantityError.invalid),
        ('1e3', QuantityError.invalid),
        ('1000000000', QuantityError.tooLarge),
      ]) {
        expect(parseQuantity(text, 'de'), (
          value: null,
          error: error,
        ), reason: text);
      }
    });

    test('a separator that may mean thousands is refused', () {
      for (final (text, german, english) in [
        ('1.000', null, 1000),
        ('12.500', null, 12500),
        // Clear after a single 0.
        ('0.125', 125, 125),
        ('0.500', 500, 500),
        ('00.125', null, 125),
        ('.125', null, 125),
        ('10.125', null, 10125),
        ('1,000', 1000, null),
        ('12,500', 12500, null),
        ('0,125', 125, 125),
        ('00,125', 125, null),
        ('1.5', 1500, 1500),
        ('1,5', 1500, 1500),
        ('1.00', 1000, 1000),
        ('1000', 1000000, 1000000),
      ]) {
        for (final (locale, value) in [('de', german), ('en', english)]) {
          expect(parseQuantity(text, locale), (
            value: value,
            error: value == null ? QuantityError.ambiguous : null,
          ), reason: '$text $locale');
        }
      }
    });

    test('can be shown with a minimum of decimals', () {
      for (final (value, text) in [
        (1000, '1,0'),
        (1500, '1,5'),
        (125, '0,125'),
      ]) {
        expect(formatQuantity(value, 'de', minDecimals: 1), text);
      }
      expect(formatQuantity(1000, 'en', minDecimals: 1), '1.0');
    });

    test('is shown in the notation of the language', () {
      for (final (value, german, english) in [
        (1500, '1,5', '1.5'),
        (2000, '2', '2'),
        (125, '0,125', '0.125'),
        (1010, '1,01', '1.01'),
        (12345, '12,345', '12.345'),
        (1234567000, '1234567', '1234567'),
        (-1500, '-1,5', '-1.5'),
      ]) {
        expect(formatQuantity(value, 'de'), german);
        expect(formatQuantity(value, 'en'), english);
        if (value < 0) continue;
        expect(parseQuantity(german, 'de').value, value);
        expect(parseQuantity(english, 'en').value, value);
      }
    });
  });

  group('EAN', () {
    test('valid codes', () {
      for (final (text, value) in [
        ('4006381333931', '4006381333931'),
        ('96385074', '96385074'),
        // UPC-A becomes an EAN-13.
        ('036000291452', '0036000291452'),
        ('0036000291452', '0036000291452'),
        (' 4 006381 333931 ', '4006381333931'),
        ('00000017', '00000017'),
      ]) {
        expect(parseEan(text), (value: value, error: null), reason: text);
      }
    });

    test('errors', () {
      for (final (text, error) in [
        ('', EanError.empty),
        (' ', EanError.empty),
        ('4006381333932', EanError.checkDigit),
        ('4006381333913', EanError.checkDigit),
        ('96385075', EanError.checkDigit),
        ('036000291453', EanError.checkDigit),
        ('123', EanError.invalid),
        ('40063813339310', EanError.invalid),
        ('400638133393a', EanError.invalid),
      ]) {
        expect(parseEan(text), (value: null, error: error), reason: text);
      }
    });
  });

  test('names and search texts', () {
    expect(normalizeName('  Rote \t  Bete '), 'Rote Bete');
    expect(searchTextOf(' ÄPFEL  Süß '), 'apfel suss');
    // Decomposed, as some keyboards and files have it.
    expect(searchTextOf('A\u0308pfel'), 'apfel');
    expect(searchTextOf('CRÈME Brûlée'), 'creme brulee');
    expect(searchTextOf('Cre\u0300me'), 'creme');
    expect(searchTextOf('Piña Señor Phở Žižkov'), 'pina senor pho zizkov');
    // Partly composed: e with dot below, followed by a circumflex.
    expect(searchTextOf('\u1eb9\u0302'), 'e');
    // Other alphabets stay as they are.
    expect(searchTextOf('Чай ガ'), 'чай ガ');
    expect(isNameTooLong('ä' * 120), isFalse);
    expect(isNameTooLong('ä' * 121), isTrue);
  });

  test('converts only between fitting units and without rounding', () {
    for (final (quantity, from, to, result) in [
      (1500, 'kg', 'g', 1500000),
      (500000, 'g', 'kg', 500),
      (1000, 'g', 'kg', 1),
      (500, 'g', 'kg', null),
      (250000, 'ml', 'l', 250),
      (2000, 'l', 'ml', 2000000),
      (1000, 'l', 'kg', null),
      (1000, 'bottle', 'l', null),
      (1000, 'bottle', 'bottle', 1000),
      (1000, 'barrel', 'barrel', 1000),
      (1000, 'barrel', 'l', null),
    ]) {
      expect(
        convertQuantity(quantity, from: from, to: to),
        result,
        reason: '$quantity $from $to',
      );
    }
  });

  test('codes of units and categories', () {
    expect(Unit.values.map((unit) => unit.code), [
      'piece', 'l', 'ml', 'kg', 'g', 'bottle', 'can', 'jar', 'bag', 'box',
      'net', //
    ]);
    expect(Unit.tryParse('barrel'), isNull);
    for (final other in ['piece', 'g', 'net']) {
      expect(convertQuantity(1000, from: 'box', to: other), isNull);
      expect(convertQuantity(1000, from: other, to: 'box'), isNull);
    }
    expect(
      {
        for (final unit in Unit.values)
          if (unit.defaultPackageQuantity == 1000) unit.code,
      },
      {'piece', 'kg', 'bottle', 'can', 'jar', 'bag', 'box', 'net'},
    );
    expect(ProductCategory.values, hasLength(30));
    expect(
      ProductCategory.values.map((category) => (category.code, category.group)),
      [
        ('food_spices', CategoryGroup.food),
        ('food_staples', CategoryGroup.food),
        ('food_bakery', CategoryGroup.food),
        ('food_breakfast', CategoryGroup.food),
        ('food_produce', CategoryGroup.food),
        ('food_meat_fish', CategoryGroup.food),
        ('food_dairy_vegan', CategoryGroup.food),
        ('food_eggs', CategoryGroup.food),
        ('food_frozen', CategoryGroup.food),
        ('food_drinks', CategoryGroup.food),
        ('food_coffee_tea', CategoryGroup.food),
        ('food_oils_fats', CategoryGroup.food),
        ('food_snacks', CategoryGroup.food),
        ('food_canned_soups', CategoryGroup.food),
        ('food_sweets', CategoryGroup.food),
        ('home_cutlery', CategoryGroup.home),
        ('home_cleaning', CategoryGroup.home),
        ('home_textiles', CategoryGroup.home),
        ('home_packaging', CategoryGroup.home),
        ('home_pets', CategoryGroup.home),
        ('home_garden', CategoryGroup.home),
        ('home_seasonal', CategoryGroup.home),
        ('care_cosmetics', CategoryGroup.care),
        ('medicine_drugs', CategoryGroup.medicine),
        ('office_supplies', CategoryGroup.office),
        ('energy_fuels', CategoryGroup.energy),
        ('tech_appliances', CategoryGroup.tech),
        ('tech_vehicles', CategoryGroup.tech),
        ('tech_tools', CategoryGroup.tech),
        ('other_misc', CategoryGroup.other),
      ],
    );
    expect(ProductCategory.tryParse('food_insects'), isNull);
    expect(ProductCategory.tryParse(null), isNull);
  });

  test('group colors are readable, symbols differ', () {
    for (final brightness in Brightness.values) {
      final surface = ColorScheme.fromSeed(
        seedColor: Colors.green,
        brightness: brightness,
      ).surface.computeLuminance();
      for (final group in CategoryGroup.values) {
        final color = group.color(brightness).computeLuminance();
        final (high, low) = color > surface
            ? (color, surface)
            : (surface, color);
        expect(
          (high + 0.05) / (low + 0.05),
          greaterThan(4.5),
          reason: '$group $brightness',
        );
      }
    }
    expect(
      CategoryGroup.values.map((group) => group.icon).toSet(),
      hasLength(CategoryGroup.values.length),
    );
    expect(CategoryGroup.values.last, CategoryGroup.other);
    for (final brightness in Brightness.values) {
      final gray = CategoryGroup.other.color(brightness);
      expect((gray.r, gray.g), (gray.g, gray.b));
    }
  });
}
