import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category.dart';
import '../../core/category_style.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../../data/repositories/product.dart';
import '../../data/repositories/product_repository.dart';
import '../../data/repositories/storage_location_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import 'product_form_page.dart';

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

  void _open([String? productId]) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ProductFormPage(
        products: widget.products,
        locations: widget.locations,
        productId: productId,
      ),
    ),
  );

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
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  spacing: 8,
                  children: [
                    _searchField(l10n),
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(child: _categoryFilter(l10n)),
                        FilterChip(
                          label: Text(l10n.productsDeleted),
                          selected: _filter.isDeleted,
                          onSelected: (value) => _setFilter(
                            category: _filter.category,
                            isDeleted: value,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(child: _list(l10n)),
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

  Widget _categoryFilter(AppLocalizations l10n) =>
      DropdownButtonFormField<String?>(
        initialValue: _filter.category,
        isExpanded: true,
        decoration: InputDecoration(labelText: l10n.productCategory),
        items: [
          DropdownMenuItem(child: Text(l10n.categoryAll)),
          for (final category in ProductCategory.values)
            DropdownMenuItem(
              value: category.code,
              child: Text(
                category.label(l10n),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          DropdownMenuItem(
            value: ProductFilter.otherCategories,
            child: Text(l10n.categoryOther),
          ),
        ],
        onChanged: (category) => _setFilter(category: category),
      );

  Widget _list(AppLocalizations l10n) => StreamBuilder(
    stream: _products,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return EmptyState(icon: Icons.error_outline, text: l10n.loadFailed);
      }
      final products = snapshot.data;
      if (products == null) return const SizedBox();
      if (products.isEmpty) {
        final isFiltered =
            _filter.text.trim().isNotEmpty || _filter.category != null;
        return EmptyState(
          icon: Icons.category_outlined,
          text: isFiltered
              ? l10n.productsNotFound
              : _filter.isDeleted
              ? l10n.productsNoneDeleted
              : l10n.productsEmpty,
        );
      }
      return ListView.builder(
        itemCount: products.length,
        itemBuilder: (context, index) => _tile(l10n, products[index]),
      );
    },
  );

  Widget _tile(AppLocalizations l10n, ProductEntry product) {
    final group = ProductCategory.tryParse(product.category)?.group;
    return ListTile(
      key: ValueKey(product.id),
      leading: Icon(
        group?.icon ?? Icons.label_outline,
        color: group?.color(Theme.of(context).brightness),
      ),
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
}
