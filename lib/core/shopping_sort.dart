/// Order of the open entries on the shopping list (B-11).
enum ShoppingSort {
  category,
  name,
  recent;

  /// Falls back to [category] if the stored value is missing or unknown.
  static ShoppingSort parse(String? code) =>
      values.asNameMap()[code] ?? category;
}
