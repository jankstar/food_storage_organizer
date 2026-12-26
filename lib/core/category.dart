enum CategoryGroup { food, home, care, medicine, office, energy, tech, other }

/// Categories of products (E-10). Codes of newer versions are kept as text.
enum ProductCategory {
  spices('food_spices', CategoryGroup.food),
  staples('food_staples', CategoryGroup.food),
  bakery('food_bakery', CategoryGroup.food),
  breakfast('food_breakfast', CategoryGroup.food),
  produce('food_produce', CategoryGroup.food),
  meatFish('food_meat_fish', CategoryGroup.food),
  dairyVegan('food_dairy_vegan', CategoryGroup.food),
  eggs('food_eggs', CategoryGroup.food),
  frozen('food_frozen', CategoryGroup.food),
  drinks('food_drinks', CategoryGroup.food),
  coffeeTea('food_coffee_tea', CategoryGroup.food),
  oilsFats('food_oils_fats', CategoryGroup.food),
  snacks('food_snacks', CategoryGroup.food),
  cannedSoups('food_canned_soups', CategoryGroup.food),
  sweets('food_sweets', CategoryGroup.food),
  cutlery('home_cutlery', CategoryGroup.home),
  cleaning('home_cleaning', CategoryGroup.home),
  textiles('home_textiles', CategoryGroup.home),
  packaging('home_packaging', CategoryGroup.home),
  pets('home_pets', CategoryGroup.home),
  garden('home_garden', CategoryGroup.home),
  seasonal('home_seasonal', CategoryGroup.home),
  cosmetics('care_cosmetics', CategoryGroup.care),
  drugs('medicine_drugs', CategoryGroup.medicine),
  officeSupplies('office_supplies', CategoryGroup.office),
  fuels('energy_fuels', CategoryGroup.energy),
  appliances('tech_appliances', CategoryGroup.tech),
  vehicles('tech_vehicles', CategoryGroup.tech),
  tools('tech_tools', CategoryGroup.tech),
  misc('other_misc', CategoryGroup.other);

  const ProductCategory(this.code, this.group);

  /// Stored and transmitted.
  final String code;
  final CategoryGroup group;

  static final Map<String, ProductCategory> _byCode = {
    for (final category in values) category.code: category,
  };

  /// Null if this version does not know [code].
  static ProductCategory? tryParse(String? code) => _byCode[code];
}
