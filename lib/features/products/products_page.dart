import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../../data/repositories/product.dart';
import '../../data/repositories/product_repository.dart';
import '../../data/repositories/storage_location_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../scanner/scanned_product.dart';
import '../scanner/scanner_page.dart';
import 'product_form_page.dart';
import 'product_image.dart';

/// List of products with search and filters (B-30, B-34).
class ProductsPage extends StatefulWidget {
  const ProductsPage({
    super.key,
    required this.products,
    required this.locations,
  });

  final ProductRepository products;
  final StorageLocationRepository locations;

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final TextEditingController _search = TextEditingController();
  ProductFilter _filter = const ProductFilter();
  late Stream<List<ProductEntry>> _products = widget.products.watch(_filter);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setFilter({String? category, bool? isDeleted}) => setState(() {
    _filter = ProductFilter(
      text: _search.text,
      category: category,
      isDeleted: isDeleted ?? _filter.isDeleted,
    );
    _products = widget.products.watch(_filter);
  });

  void _onSearch() => _setFilter(category: _filter.category);

  void _open([String? productId, String? scannedEan]) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductFormPage(
          products: widget.products,
          locations: widget.locations,
          productId: productId,
          scannedEan: scannedEan,
        ),
      ),
    ),
  );

  /// Opens the product of an EAN, or a new one for it (B-47).
  Future<void> _scan() async {
    final ean = await Navigator.of(context)
        .push(MaterialPageRoute<String>(builder: (_) => const ScannerPage()));
    if (ean == null || !mounted) return;
    final product = await resolveScan(context, widget.products, ean);
    if (product == null || !mounted) return;
    final id = product.productId;
    _open(id, id == null ? ean : null);
  }

  Future<void> _restore(ProductEntry product) async {
    final messenger = ScaffoldMessenger.of(context);
    final errorText = AppLocalizations.of(context).productNotSaved;
    try {
      await widget.products.restore(product.id);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PageShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true): _open,
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.areaProducts),
          actions: [
            IconButton(
              onPressed: _scan,
              tooltip: l10n.scan,
              icon: const Icon(Icons.barcode_reader),
            ),
            IconButton(
              onPressed: _open,
              tooltip: l10n.productNew,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _searchField(l10n),
              ),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    // Leaves the whole height to the list when scrolling.
                    SliverToBoxAdapter(child: _filters(l10n)),
                    _list(l10n),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchField(AppLocalizations l10n) => TextField(
    controller: _search,
    onChanged: (_) => _onSearch(),
    autocorrect: false,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      labelText: l10n.productsSearch,
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _search.text.isEmpty
          ? null
          : IconButton(
              onPressed: () {
                _search.clear();
                _onSearch();
              },
              tooltip: l10n.searchClear,
              icon: const Icon(Icons.clear),
            ),
    ),
  );

  Widget _filters(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        _categoryFilter(l10n),
        FilterChip(
          label: Text(l10n.productsDeleted, overflow: TextOverflow.ellipsis),
          selected: _filter.isDeleted,
          onSelected: (value) =>
              _setFilter(category: _filter.category, isDeleted: value),
        ),
      ],
    ),
  );

  Widget _categoryFilter(AppLocalizations l10n) =>
      DropdownButtonFormField<String?>(
        initialValue: _filter.category,
        isExpanded: true,
        decoration: InputDecoration(labelText: l10n.productCategory),
        items: [
          DropdownMenuItem(
            child: Text(l10n.categoryAll, overflow: TextOverflow.ellipsis),
          ),
          for (final category in ProductCategory.values)
            DropdownMenuItem(
              value: category.code,
              child: Text(
                category.label(l10n),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          DropdownMenuItem(
            value: ProductFilter.unknownCategories,
            child: Text(l10n.categoryUnknown, overflow: TextOverflow.ellipsis),
          ),
          DropdownMenuItem(
            value: ProductFilter.noCategory,
            child: Text(l10n.categoryNone, overflow: TextOverflow.ellipsis),
          ),
        ],
        onChanged: (category) => _setFilter(category: category),
      );

  Widget _list(AppLocalizations l10n) => StreamBuilder(
    stream: _products,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _message(Icons.error_outline, l10n.loadFailed);
      }
      final products = snapshot.data;
      if (products == null) return const SliverToBoxAdapter();
      if (products.isEmpty) {
        final isFiltered =
            _filter.text.trim().isNotEmpty || _filter.category != null;
        return _message(
          Icons.category_outlined,
          isFiltered
              ? l10n.productsNotFound
              : _filter.isDeleted
              ? l10n.productsNoneDeleted
              : l10n.productsEmpty,
        );
      }
      return SliverList.builder(
        itemCount: products.length,
        itemBuilder: (context, index) => _tile(l10n, products[index]),
      );
    },
  );

  Widget _message(IconData icon, String text) => SliverFillRemaining(
    hasScrollBody: false,
    child: EmptyState(icon: icon, text: text),
  );

  Widget _tile(AppLocalizations l10n, ProductEntry product) => ListTile(
    key: ValueKey(product.id),
    leading: ProductImage(url: product.imageUrl, category: product.category),
    title: Text(product.name),
    subtitle: Text(categoryLabel(l10n, product.category)),
    trailing: product.isDeleted
        ? TextButton(
            onPressed: () => _restore(product),
            child: Text(l10n.restore),
          )
        : null,
    onTap: product.isDeleted ? null : () => _open(product.id),
  );
}
