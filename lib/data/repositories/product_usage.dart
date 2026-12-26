import 'package:drift/drift.dart';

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

/// For as long as there is neither a shopping list nor a storage.
class NoProductUsage implements ProductUsage {
  const NoProductUsage();

  @override
  Future<Set<ProductUsePlace>> placesOf(String productId) async => const {};

  @override
  Expression<bool> isUsed(Expression<String> productId) =>
      const Constant(false);
}
