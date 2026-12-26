import 'package:drift/drift.dart';

import '../db/app_database.dart';
import 'shopping_item.dart';

/// Where a product can still be in use (F-13).
enum ProductUsePlace { shoppingList, storage }

/// Knows which products are in use.
abstract interface class ProductUsage {
  /// Where the product is in use. Runs in the transaction of the caller.
  Future<Set<ProductUsePlace>> placesOf(String productId);

  /// Whether a product is in use, as part of a query for products. Streams
  /// notice changes of all tables it reads.
  Expression<bool> isUsed(Expression<String> productId);
}

/// Products on the shopping list or in the cart. The storage follows in
/// stage 4.
class ShoppingProductUsage implements ProductUsage {
  const ShoppingProductUsage(this._database);

  final AppDatabase _database;

  @override
  Future<Set<ProductUsePlace>> placesOf(String productId) async {
    final entries = await _entriesOf(Constant(productId)).get();
    return {if (entries.isNotEmpty) ProductUsePlace.shoppingList};
  }

  @override
  Expression<bool> isUsed(Expression<String> productId) =>
      existsQuery(_entriesOf(productId));

  SimpleSelectStatement<$ShoppingItemsTable, ShoppingItemRow> _entriesOf(
    Expression<String> productId,
  ) =>
      _database.select(_database.shoppingItems)
        ..where((i) => i.productId.equalsExp(productId) & isOnList(i));
}
