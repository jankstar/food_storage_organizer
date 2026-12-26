import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/category_style.dart';
import '../../core/names.dart';
import '../../core/shopping_sort.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../../core/widgets/undo_snack_bar.dart';
import '../../data/repositories/product_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/shopping_item.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../data/repositories/storage_location_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../products/product_form_page.dart';
import '../scanner/scanned_product.dart';
import '../scanner/scanner_page.dart';
import 'shopping_input.dart';
import 'shopping_item_page.dart';
import 'shopping_sections.dart';
import 'shopping_tile.dart';

/// Shopping list (B-10 to B-18).
class ShoppingPage extends StatefulWidget {
  const ShoppingPage({
    super.key,
    required this.shopping,
    required this.products,
    required this.locations,
    required this.settings,
  });

  final ShoppingRepository shopping;
  final ProductRepository products;
  final StorageLocationRepository locations;
  final SettingsRepository settings;

  @override
  State<ShoppingPage> createState() => _ShoppingPageState();
}

class _ShoppingPageState extends State<ShoppingPage>
    implements ShoppingActions {
  final FocusNode _inputFocus = FocusNode();
  final TextEditingController _input = TextEditingController();

  /// Not stored (B-27).
  ShoppingMode _mode = ShoppingMode.add;
  final Map<String, FocusNode> _nodes = {};
  late final StreamSubscription<List<ShoppingEntry>> _entriesSubscription;
  late final StreamSubscription<ShoppingSort> _sortSubscription;

  /// Null until they are loaded.
  List<ShoppingEntry>? _entries;
  ShoppingSort? _sort;
  bool _hasError = false;

  /// Swiped away, but maybe still reported by the database.
  final Set<String> _swiped = {};

  /// A [ShoppingSection] for its heading, or a [ShoppingEntry].
  List<Object> _rows = const [];

  /// What [_rows] are filtered by. Empty for the whole list.
  String _filter = '';
  Map<String, int> _positions = const {};

  @override
  void initState() {
    super.initState();
    _entriesSubscription = widget.shopping.watch().listen((entries) {
      _swiped.retainAll({for (final entry in entries) entry.id});
      _entries = entries;
      _hasError = false;
      _arrange();
    }, onError: (_) => setState(() => _hasError = true));
    _sortSubscription = widget.settings.watchShoppingSort().listen((sort) {
      _sort = sort;
      _arrange();
    }, onError: (_) => setState(() => _hasError = true));
  }

  @override
  void dispose() {
    unawaited(_entriesSubscription.cancel());
    unawaited(_sortSubscription.cancel());
    _inputFocus.dispose();
    _input.dispose();
    super.dispose();
  }

  void _arrange() {
    final (entries, sort) = (_entries, _sort);
    if (entries == null || sort == null) return;
    setState(() {
      _filter = _mode == ShoppingMode.search ? searchTextOf(_input.text) : '';
      _rows = [
        for (final section in sectionsOf([
          for (final entry in entries)
            if (!_swiped.contains(entry.id) && entry.matches(_filter)) entry,
        ], sort)) ...[
          if (section.kind != SectionKind.plain) section,
          ...section.entries,
        ],
      ];
      _positions = {
        for (final (index, row) in _rows.indexed)
          if (row is ShoppingEntry) row.id: index,
      };
    });
  }

  void _setMode(ShoppingMode mode) {
    setState(() => _mode = mode);
    _arrange();
  }

  /// With a shortcut (B-17).
  void _enter(ShoppingMode mode) {
    _setMode(mode);
    _inputFocus.requestFocus();
  }

  /// Runs a change of the database and reports a failure. Returns null then.
  Future<T?> _try<T extends Object>(Future<T> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    final errorText = AppLocalizations.of(context).itemNotSaved;
    try {
      return await action();
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
      return null;
    }
  }

  /// [undo] returns whether it was still possible.
  void _offerUndo(String text, Future<bool> Function() undo) {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    showUndoSnackBar(
      messenger,
      text: text,
      undoLabel: l10n.undo,
      onUndo: () async {
        String? message;
        try {
          if (!await undo()) message = l10n.undoImpossible;
        } catch (_) {
          message = l10n.itemNotSaved;
        }
        if (message != null) {
          messenger.showSnackBar(SnackBar(content: Text(message)));
        }
      },
    );
  }

  /// A scan is always confirmed with the quantity (B-45).
  Future<bool> _add(
    Future<ItemAddition> Function() action, {
    bool isScan = false,
  }) async {
    final addition = await _try(action);
    if (addition == null) return false;
    if (!mounted) return true;
    final l10n = AppLocalizations.of(context);
    final total = quantityLabel(l10n, addition.total, addition.totalUnit);
    _offerUndo(
      isScan
          ? l10n.itemScanned(addition.name, total)
          : addition.isNew
          ? l10n.itemAdded(addition.name)
          : l10n.itemIncreased(addition.name, total),
      () => widget.shopping.undoAddition(addition),
    );
    return true;
  }

  void _scan() => unawaited(
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => ScannerPage(onEan: _onEan))),
  );

  /// Adds a scanned product. An unknown one is created first, which covers the
  /// scanner until then (B-45, B-46).
  Future<void> _onEan(String ean) async {
    final navigator = Navigator.of(context);
    final product = await resolveScan(context, widget.products, ean);
    if (product == null || !mounted) return;
    if (product.productId case final id?) {
      await _add(() => widget.shopping.addProduct(id), isScan: true);
      return;
    }
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ProductFormPage(
          products: widget.products,
          locations: widget.locations,
          scannedEan: ean,
          onChosen: (id) =>
              _add(() => widget.shopping.addProduct(id), isScan: true),
        ),
      ),
    );
  }

  Future<void> _complete() async {
    final completion = await _try(
      () async => (await widget.shopping.complete(),),
    );
    if (completion case (final completion?,) when mounted) {
      _offerUndo(
        AppLocalizations.of(context).shoppingCompleted,
        () => widget.shopping.undoCompletion(completion),
      );
    }
  }

  Future<void> _delete(ShoppingEntry entry) async {
    final isDeleted = await _try(() => widget.shopping.delete(entry.id));
    if (!mounted) return;
    if (isDeleted == null) {
      // Not gone after all.
      _swiped.remove(entry.id);
      return _arrange();
    }
    if (isDeleted) _offerRestore(entry);
  }

  void _offerRestore(ShoppingEntry entry) {
    final l10n = AppLocalizations.of(context);
    _offerUndo(l10n.itemDeleted(entryName(l10n, entry)), () async {
      await widget.shopping.restore(entry.id);
      // The database may never have reported the list without the entry.
      if (mounted && _swiped.remove(entry.id)) _arrange();
      return true;
    });
  }

  @override
  void delete(ShoppingEntry entry) => unawaited(_delete(entry));

  @override
  void deleteSwiped(ShoppingEntry entry) {
    _swiped.add(entry.id);
    _arrange();
    unawaited(_delete(entry));
  }

  @override
  Future<void> toggleCart(ShoppingEntry entry) => _try(() async {
    await widget.shopping.setInCart(entry.id, isInCart: !entry.isInCart);
    return true;
  });

  @override
  void changeByStep(ShoppingEntry entry, {required bool isIncrease}) =>
      unawaited(
        _try(() async {
          await widget.shopping.changeByStep(entry.id, isIncrease: isIncrease);
          return true;
        }),
      );

  @override
  Future<void> open(ShoppingEntry entry) async {
    final isDeleted = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => ShoppingItemPage(
          itemId: entry.id,
          shopping: widget.shopping,
          products: widget.products,
          locations: widget.locations,
        ),
      ),
    );
    if (mounted && (isDeleted ?? false)) _offerRestore(entry);
  }

  @override
  void register(String id, FocusNode node) => _nodes[id] = node;

  @override
  void unregister(String id, FocusNode node) {
    if (_nodes[id] == node) _nodes.remove(id);
  }

  @override
  void moveFocus(ShoppingEntry entry) {
    final position = _positions[entry.id];
    if (position == null) return;
    final next = _rows
        .skip(position + 1)
        .followedBy(_rows.take(position).toList().reversed)
        .whereType<ShoppingEntry>()
        .firstOrNull;
    _nodes[next?.id]?.requestFocus();
  }

  Future<void> _select(ShoppingSort sort) async {
    final messenger = ScaffoldMessenger.of(context);
    final errorText = AppLocalizations.of(context).settingNotSaved;
    try {
      await widget.settings.setShoppingSort(sort);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isAnyInCart =
        _rows.lastOrNull is ShoppingEntry &&
        (_rows.last as ShoppingEntry).isInCart;
    return PageShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true): () =>
            _enter(ShoppingMode.add),
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): () =>
            _enter(ShoppingMode.search),
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.areaShopping),
          actions: [
            IconButton(
              onPressed: _scan,
              tooltip: l10n.scan,
              icon: const Icon(Icons.barcode_reader),
            ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              children: [
                Expanded(
                  child: ShoppingInput(
                    products: widget.products,
                    mode: _mode,
                    onMode: _setMode,
                    controller: _input,
                    onChanged: _arrange,
                    focusNode: _inputFocus,
                    onText: (text) => _add(() => widget.shopping.addText(text)),
                    onProduct: (id) =>
                        _add(() => widget.shopping.addProduct(id)),
                    builder: (putOnList) => _list(l10n, putOnList),
                  ),
                ),
                // Would also affect entries that are not shown. With very large
                // text and the keyboard, there is only room for the field.
                if (isAnyInCart &&
                    _filter.isEmpty &&
                    constraints.maxHeight >=
                        MediaQuery.textScalerOf(context).scale(120))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _complete,
                        icon: const Icon(Icons.done_all),
                        label: Text(l10n.completeShopping),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(AppLocalizations l10n, VoidCallback putOnList) {
    if (_hasError) {
      return EmptyState(icon: Icons.error_outline, text: l10n.loadFailed);
    }
    final sort = _sort;
    if (_entries == null || sort == null) return const SizedBox();
    if (_rows.isEmpty && _filter.isNotEmpty) {
      return EmptyState(
        icon: Icons.search_off,
        text: l10n.shoppingNotFound,
        // Belongs to the field, so that the keyboard stays open.
        action: TextFieldTapRegion(
          child: FilledButton(
            onPressed: putOnList,
            child: Text(l10n.shoppingPut(normalizeName(_input.text))),
          ),
        ),
      );
    }
    if (_rows.isEmpty) {
      return EmptyState(
        icon: Icons.shopping_cart_outlined,
        text: l10n.shoppingEmpty,
        hint: l10n.shoppingEmptyHint,
      );
    }
    return CustomScrollView(
      // Another search begins at the top.
      key: ValueKey(_filter),
      slivers: [
        SliverToBoxAdapter(child: _sortField(l10n, sort)),
        SliverList.builder(
          itemCount: _rows.length,
          // Keeps the state of entries that move.
          findChildIndexCallback: (key) =>
              key is ValueKey<String> ? _positions[key.value] : null,
          itemBuilder: (context, index) => switch (_rows[index]) {
            final ShoppingEntry entry => ShoppingTile(
              key: ValueKey(entry.id),
              entry: entry,
              actions: this,
            ),
            final row => _Heading(row as ShoppingSection),
          },
        ),
      ],
    );
  }

  Widget _sortField(AppLocalizations l10n, ShoppingSort sort) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: DropdownButtonFormField<ShoppingSort>(
      initialValue: sort,
      isExpanded: true,
      decoration: InputDecoration(labelText: l10n.sort),
      items: [
        for (final sort in ShoppingSort.values)
          DropdownMenuItem(value: sort, child: Text(sort.label(l10n))),
      ],
      onChanged: (sort) => _select(sort!),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.section);

  final ShoppingSection section;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final group = section.category?.group;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Row(
          spacing: 8,
          children: [
            Icon(
              section.kind == SectionKind.cart
                  ? Icons.shopping_cart
                  : group?.icon ?? Icons.label_outline,
              size: 20,
              color: group?.color(theme.brightness),
            ),
            Expanded(
              child: Text(switch (section.kind) {
                SectionKind.cart => l10n.inCart,
                _ => categoryLabel(
                  l10n,
                  section.category?.code ?? section.entries.first.category,
                ),
              }, style: theme.textTheme.titleSmall),
            ),
          ],
        ),
      ),
    );
  }
}
