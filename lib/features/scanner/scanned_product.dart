import 'package:material_ui/material_ui.dart';

import '../../data/repositories/product.dart';
import '../../data/repositories/product_repository.dart';
import '../../l10n/app_localizations.dart';

/// What to do with a scanned EAN: use the product [productId], or create one
/// if it is null.
typedef ScannedProduct = ({String? productId});

enum _Choice { restore, create }

/// Looks for [ean] among the own products, before any search on the internet
/// (F-91). Offers to restore a deleted product (F-98). Returns null if the
/// user gives up or something fails, which is reported.
Future<ScannedProduct?> resolveScan(
  BuildContext context,
  ProductRepository products,
  String ean,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void report(String text) =>
      messenger.showSnackBar(SnackBar(content: Text(text)));

  final ProductEntry? product;
  try {
    product = await products.findByEan(ean);
  } catch (_) {
    report(l10n.loadFailed);
    return null;
  }
  if (product == null) return (productId: null);
  if (!product.isDeleted) return (productId: product.id);
  if (!context.mounted) return null;
  final choice = await showDialog<_Choice>(
    context: context,
    // Covers the scanner, which turns the camera off.
    useRootNavigator: false,
    builder: (context) => AlertDialog(
      title: Text(l10n.nameDeletedTitle),
      content: Text(l10n.eanDeletedText(ean, product!.name)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_Choice.create),
          child: Text(l10n.nameDeletedCreate),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_Choice.restore),
          child: Text(l10n.restore),
        ),
      ],
    ),
  );
  switch (choice) {
    case _Choice.create:
      return (productId: null);
    case _Choice.restore:
      try {
        await products.restore(product.id);
      } catch (_) {
        report(l10n.productNotSaved);
        return null;
      }
      return (productId: product.id);
    case null:
      return null;
  }
}
