import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/core/category.dart';
import 'package:food_storage_organizer/l10n/app_localizations.dart';
import 'package:food_storage_organizer/l10n/value_labels.dart';

void main() {
  test('categories are named in German and English', () {
    final german = lookupAppLocalizations(const Locale('de'));
    final english = lookupAppLocalizations(const Locale('en'));
    expect(
      [
        for (final ProductCategory(:code) in ProductCategory.values)
          (code, categoryLabel(german, code), categoryLabel(english, code)),
      ],
      const [
        ('food_spices', 'Gewürze/Salz/Zucker', 'Spices/salt/sugar'),
        ('food_staples', 'Mehl/Reis/Hülsenfrüchte', 'Flour/rice/pulses'),
        ('food_bakery', 'Brot/Backwaren', 'Bread/bakery'),
        ('food_breakfast', 'Frühstück/Aufstriche', 'Breakfast/spreads'),
        ('food_produce', 'Kartoffeln/Gemüse/Obst', 'Potatoes/vegetables/fruit'),
        ('food_meat_fish', 'Fleisch/Wurst/Fisch', 'Meat/sausage/fish'),
        ('food_dairy_vegan', 'Käse/Milchprodukte/Vegan', 'Cheese/dairy/vegan'),
        ('food_eggs', 'Eier', 'Eggs'),
        ('food_frozen', 'Tiefkühlprodukte/Eis', 'Frozen food/ice cream'),
        ('food_drinks', 'Getränke', 'Drinks'),
        ('food_coffee_tea', 'Kaffee/Tee', 'Coffee/tea'),
        (
          'food_oils_fats',
          'Speiseöl/-fett/Margarine',
          'Cooking oil/fat/margarine',
        ),
        ('food_snacks', 'Snacks/Dauergebäck', 'Snacks/biscuits'),
        (
          'food_canned_soups',
          'Suppen/Konserven/Fertiggerichte',
          'Soups/canned food/ready meals',
        ),
        ('food_sweets', 'Süßwaren', 'Sweets'),
        ('home_cutlery', 'Messer/Besteck', 'Knives/cutlery'),
        (
          'home_cleaning',
          'Reinigung/Waschmittel/Haushaltspapier',
          'Cleaning/laundry/household paper',
        ),
        ('home_textiles', 'Textilien/Schuhe/Taschen', 'Textiles/shoes/bags'),
        ('home_packaging', 'Verpackung/Lagerung', 'Packaging/storage'),
        ('home_pets', 'Tierbedarf', 'Pet supplies'),
        ('home_garden', 'Garten/Balkon', 'Garden/balcony'),
        ('home_seasonal', 'Saison/Deko/Party', 'Seasonal/decoration/party'),
        ('care_cosmetics', 'Kosmetik/Körperpflege', 'Cosmetics/personal care'),
        (
          'medicine_drugs',
          'Arzneimittel/Verbandsstoffe/Vitamine',
          'Medicines/dressings/vitamins',
        ),
        (
          'office_supplies',
          'Schreibwaren/Bürobedarf',
          'Stationery/office supplies',
        ),
        (
          'energy_fuels',
          'Treibstoffe/Brennstoffe',
          'Motor fuels/heating fuels',
        ),
        (
          'tech_appliances',
          'Elektrogeräte/Zubehör',
          'Electrical appliances/accessories',
        ),
        ('tech_vehicles', 'Fahrrad/Auto/Zubehör', 'Bicycle/car/accessories'),
        ('tech_tools', 'Werkzeug/Baumarkt', 'Tools/hardware store'),
        ('other_misc', 'Sonstiges/Unsortiert', 'Miscellaneous/unsorted'),
      ],
    );
    expect(categoryLabel(german, 'food_insects'), 'Unbekannte Kategorie');
    expect(categoryLabel(english, 'food_insects'), 'Unknown category');
  });
}
