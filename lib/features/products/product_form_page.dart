import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/category.dart';
import '../../core/ean.dart';
import '../../core/names.dart';
import '../../core/quantity.dart';
import '../../core/unit.dart';
import '../../core/widgets/discard_dialog.dart';
import '../../core/widgets/keyboard_dismisser.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/link_button.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../../core/widgets/undo_snack_bar.dart';
import '../../data/ean/links.dart';
import '../../data/ean/open_food_facts.dart';
import '../../data/ean/product_lookup.dart';
import '../../data/repositories/product.dart';
import '../../data/repositories/product_repository.dart';
import '../../data/repositories/storage_location_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../scanner/scanner_page.dart';
import 'product_image.dart';

/// Creates or edits a product (B-32 to B-34).
class ProductFormPage extends StatefulWidget {
  const ProductFormPage({
    super.key,
    required this.products,
    required this.locations,
    this.productId,
    this.initialName = '',
    this.scannedEan,
    this.onChosen,
  });

  final ProductRepository products;
  final StorageLocationRepository locations;

  /// Null for a new product.
  final String? productId;

  /// Suggested name of a new product.
  final String initialName;

  /// Added to the product. For a new one, it is looked up on the internet
  /// once (F-91, F-96).
  final String? scannedEan;

  /// Called with the created product, or an existing one the user has chosen
  /// instead because of its name. Must not throw.
  final Future<void> Function(String productId)? onChosen;

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

/// What to do about something that belongs to another product.
enum _Conflict { open, proceed }

class _ProductFormPageState extends State<ProductFormPage> {
  final GlobalKey<FormState> _form = GlobalKey();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _packageQuantity = TextEditingController();
  final TextEditingController _minStock = TextEditingController();
  final TextEditingController _maxStock = TextEditingController();
  final TextEditingController _ean = TextEditingController();
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _eanFocus = FocusNode();
  late final Stream<List<StorageLocation>> _locations = widget.locations
      .watchAll();

  /// The stored values, null until they are loaded.
  ProductDraft? _original;
  bool _isMissing = false;
  bool _hasLoadError = false;
  bool _isBusy = false;

  String? _category;
  String _unit = const ProductDraft().unit;
  String? _packageUnit;
  bool _isStocked = true;
  String? _locationId;
  Set<String> _eans = {};
  final Set<EanMove> _moves = {};
  EanError? _eanError;

  String? _imageUrl;

  /// Whether the scanned EAN is being looked up.
  bool _isSearching = false;
  final Completer<void> _lookupCancelled = Completer();
  LookupResult? _lookup;

  /// Package of a new product according to the lookup.
  ({int quantity, String unit})? _suggestedPackage;

  /// Language the form was last shown in.
  String? _locale;

  /// Whether the fields show errors, which then have to be translated.
  bool _isValidated = false;

  /// Input right after loading, to notice changes (B-33).
  List<Object?> _initialInput = const [];

  bool get _isNew => widget.productId == null;

  static String _quantityText(int? quantity, String locale) =>
      quantity == null ? '' : formatQuantity(quantity, locale);

  /// Suggested package of a new product with [unit], which may be cleared
  /// (B-32).
  static ({String text, String? unit}) _defaultPackage(
    String unit,
    String locale,
  ) => switch (Unit.tryParse(unit)?.defaultPackageQuantity) {
    null => (text: '', unit: null),
    final quantity => (
      text: formatQuantity(quantity, locale, minDecimals: 1),
      unit: unit,
    ),
  };

  String _packageText(ProductDraft draft, String locale) => !_isNew
      ? _quantityText(draft.packageQuantity, locale)
      : _suggestedPackage != null
      ? formatQuantity(_suggestedPackage!.quantity, locale)
      : _defaultPackage(draft.unit, locale).text;

  /// Also changes the package of a new product, unless the user has edited it.
  void _selectUnit(String unit) {
    final before = _defaultPackage(_unit, _locale!);
    final isUntouched =
        _isNew && (text: _packageQuantity.text, unit: _packageUnit) == before;
    setState(() => _unit = unit);
    if (!isUntouched) return;
    final package = _defaultPackage(unit, _locale!);
    setState(() => _packageUnit = package.unit);
    _packageQuantity.text = package.text;
  }

  // Positions in [_input].
  static const _nameIndex = 0;
  static const _packageQuantityIndex = 3;
  static const _packageUnitIndex = 4;
  static const _minStockIndex = 5;
  static const _maxStockIndex = 6;

  List<Object?> get _input => [
    _name.text,
    _category,
    _unit,
    _packageQuantity.text,
    _packageUnit,
    _minStock.text,
    _maxStock.text,
    _isStocked,
    _locationId,
    (_eans.toList()..sort()).join(' '),
  ];

  bool get _hasChanges =>
      _original != null && !listEquals(_input, _initialInput);

  @override
  void initState() {
    super.initState();
    for (final text in [_name, _packageQuantity, _minStock, _maxStock, _ean]) {
      text.addListener(_onInput);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = AppLocalizations.of(context).localeName;
    if (locale == _locale) return;
    final isFirst = _locale == null;
    _locale = locale;
    if (isFirst) {
      unawaited(_load());
    } else {
      // The fields cannot change while they are being built.
      WidgetsBinding.instance.addPostFrameCallback((_) => _translate(locale));
    }
  }

  /// Shows untouched quantities and visible errors in the new language. Input
  /// of the user stays as it is.
  void _translate(String locale) {
    final original = _original;
    if (!mounted || original == null || locale != _locale) return;
    final initialInput = [..._initialInput];
    for (final (controller, text, index) in [
      (_packageQuantity, _packageText(original, locale), _packageQuantityIndex),
      (_minStock, _quantityText(original.minStock, locale), _minStockIndex),
      (_maxStock, _quantityText(original.maxStock, locale), _maxStockIndex),
    ]) {
      final isUntouched = controller.text == initialInput[index];
      initialInput[index] = text;
      if (isUntouched && controller.text != text) controller.text = text;
    }
    setState(() => _initialInput = initialInput);
    if (_isValidated) _form.currentState?.validate();
  }

  @override
  void dispose() {
    _cancelLookup();
    for (final text in [_name, _packageQuantity, _minStock, _maxStock, _ean]) {
      text.dispose();
    }
    _nameFocus.dispose();
    _eanFocus.dispose();
    super.dispose();
  }

  void _onInput() => setState(() {});

  Future<void> _load() async {
    final id = widget.productId;
    if (id == null) {
      _fill(ProductDraft(name: widget.initialName));
      if (widget.scannedEan case final ean?) await _lookUp(ean);
      return;
    }
    try {
      final draft = await widget.products.load(id);
      if (!mounted) return;
      setState(() => draft == null ? _isMissing = true : _fill(draft));
    } catch (_) {
      if (mounted) setState(() => _hasLoadError = true);
    }
  }

  void _cancelLookup() {
    if (!_lookupCancelled.isCompleted) _lookupCancelled.complete();
  }

  Future<void> _lookUp(String ean) async {
    _isSearching = true;
    final result = await AppServicesScope.servicesOf(context).lookup
        .byEan(ean, cancelled: _lookupCancelled.future);
    if (!mounted || _lookupCancelled.isCompleted) return;
    setState(() {
      _isSearching = false;
      _lookup = result;
    });
    if (result is LookupFound) _suggest(result.suggestion);
    // The name is up to the user now, who may already be typing elsewhere.
    if (_name.text.isEmpty && FocusScope.of(context).focusedChild == null) {
      _nameFocus.requestFocus();
    }
  }

  /// Fills what the user has left empty (F-94). This does not count as input
  /// of the user, so leaving the page does not ask.
  void _suggest(ProductSuggestion suggestion) {
    final initialInput = [..._initialInput];
    if (suggestion.name case final name? when _name.text.trim().isEmpty) {
      _name.text = name;
      initialInput[_nameIndex] = name;
    }
    final isPackageUntouched =
        _packageQuantity.text.trim().isEmpty ||
        (text: _packageQuantity.text, unit: _packageUnit) ==
            _defaultPackage(_unit, _locale!);
    if (suggestion
        case ProductSuggestion(
          packageQuantity: final quantity?,
          packageUnit: final unit?,
        )
        when isPackageUntouched) {
      _suggestedPackage = (quantity: quantity, unit: unit);
      _packageUnit = unit;
      _packageQuantity.text = formatQuantity(quantity, _locale!);
      initialInput[_packageQuantityIndex] = _packageQuantity.text;
      initialInput[_packageUnitIndex] = unit;
    }
    setState(() {
      _imageUrl = suggestion.imageUrl;
      _initialInput = initialInput;
    });
  }

  void _fill(ProductDraft draft) {
    _original = draft;
    _category = draft.category;
    _unit = draft.unit;
    _packageUnit = _isNew
        ? _defaultPackage(draft.unit, _locale!).unit
        : draft.packageUnit;
    _isStocked = draft.isStocked;
    _locationId = draft.defaultLocationId;
    _imageUrl = draft.imageUrl;
    _eans = {...draft.eans, if (_isNew) ?widget.scannedEan};
    for (final (controller, text) in [
      (_name, draft.name),
      (_packageQuantity, _packageText(draft, _locale!)),
      (_minStock, _quantityText(draft.minStock, _locale!)),
      (_maxStock, _quantityText(draft.maxStock, _locale!)),
    ]) {
      // Called while building or in setState, so without notifying.
      controller
        ..removeListener(_onInput)
        ..text = text
        ..addListener(_onInput);
    }
    _initialInput = _input;
    // Still has to be saved.
    if (!_isNew) _eans.addAll({?widget.scannedEan});
  }

  ProductDraft _draft() {
    final packageQuantity = parseQuantity(
      _packageQuantity.text,
      _locale!,
    ).value;
    // Not checked while they are hidden, so they may be malformed.
    int? stock(TextEditingController controller, int? original) {
      final (:value, :error) = parseQuantity(controller.text, _locale!);
      return error == null || error == QuantityError.empty ? value : original;
    }

    return ProductDraft(
      name: normalizeName(_name.text),
      category: _category,
      unit: _unit,
      packageQuantity: packageQuantity,
      packageUnit: _packageUnit,
      imageUrl: _imageUrl,
      minStock: stock(_minStock, _original!.minStock),
      maxStock: stock(_maxStock, _original!.maxStock),
      isStocked: _isStocked,
      defaultLocationId: _locationId,
      eans: _eans,
    );
  }

  Future<void> _save() async {
    final form = _form.currentState;
    if (_isBusy || form == null) return;
    final invalid = form.validateGranularly();
    _isValidated = invalid.isNotEmpty;
    if (invalid.isNotEmpty) {
      unawaited(Scrollable.ensureVisible(invalid.first.context));
      return;
    }
    // An EAN that was typed but not added yet.
    if (_ean.text.trim().isNotEmpty && !await _addEan()) return;
    if (!mounted || _isBusy) return;
    // Late suggestions must not change what is being saved.
    _cancelLookup();
    setState(() {
      _isBusy = true;
      _isSearching = false;
    });
    final isSaved = await _store();
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (isSaved) Navigator.of(context).pop();
  }

  /// Asks about conflicts until the product is stored or the user gives up.
  Future<bool> _store() async {
    final draft = _draft();
    var allowSameName = false;
    while (mounted) {
      try {
        if (widget.productId case final id?) {
          await widget.products.update(
            id,
            original: _original!,
            draft: draft,
            allowSameName: allowSameName,
            moves: _moves,
          );
        } else {
          final id = await widget.products.create(
            draft,
            allowSameName: allowSameName,
            moves: _moves,
          );
          await widget.onChosen?.call(id);
        }
        return true;
      } on ProductNameExistsException catch (error) {
        if (!mounted) return false;
        switch (await _askAboutName(error.existing)) {
          case _Conflict.open:
            await widget.onChosen?.call(error.existing.id);
            _replaceWith(error.existing.id, scannedEan: widget.scannedEan);
            return false;
          case _Conflict.proceed:
            allowSameName = true;
          case null:
            return false;
        }
      } on ProductNameDeletedException catch (error) {
        if (!mounted) return false;
        switch (await _askAboutDeleted(error.deleted)) {
          case _Conflict.open:
            await _restoreInstead(error.deleted.id);
            return false;
          case _Conflict.proceed:
            allowSameName = true;
          case null:
            return false;
        }
      } on EanTakenException catch (error) {
        if (!mounted || !await _resolveEan(error.ean, error.owner)) {
          return false;
        }
      } catch (_) {
        if (mounted) {
          _showMessage(AppLocalizations.of(context).productNotSaved);
        }
        return false;
      }
    }
    return false;
  }

  /// Fills the field for EANs only (B-40).
  Future<void> _scan() async {
    final ean = await Navigator.of(context)
        .push(MaterialPageRoute<String>(builder: (_) => const ScannerPage()));
    if (ean == null || !mounted) return;
    _ean.text = ean;
    await _addEan();
  }

  /// Adds the typed EAN. Returns whether there is nothing left to add.
  Future<bool> _addEan() async {
    final l10n = AppLocalizations.of(context);
    final (value: ean, :error) = parseEan(_ean.text);
    if (ean == null) {
      setState(() => _eanError = error);
      _eanFocus.requestFocus();
      return false;
    }
    if (!_eans.contains(ean) && !_original!.eans.contains(ean)) {
      final ProductEntry? owner;
      try {
        owner = await widget.products.ownerOf(ean);
      } catch (_) {
        if (mounted) _showMessage(l10n.loadFailed);
        return false;
      }
      if (!mounted) return false;
      if (owner != null &&
          owner.id != widget.productId &&
          !_moves.contains((ean: ean, ownerId: owner.id)) &&
          !await _resolveEan(ean, owner)) {
        return false;
      }
      if (!mounted) return false;
    }
    setState(() {
      _eans.add(ean);
      _eanError = null;
      _ean.clear();
    });
    return true;
  }

  /// Returns whether [ean] may be taken from [owner] (F-11).
  Future<bool> _resolveEan(String ean, ProductEntry owner) async {
    final l10n = AppLocalizations.of(context);
    final choice = await _ask(
      title: l10n.eanTakenTitle,
      text: l10n.eanTakenText(ean, owner.name),
      open: l10n.open,
      proceed: l10n.eanMove,
    );
    if (!mounted) return false;
    switch (choice) {
      case _Conflict.open:
        if (!_hasChanges || await _confirmDiscard()) _replaceWith(owner.id);
        return false;
      case _Conflict.proceed:
        _moves.add((ean: ean, ownerId: owner.id));
        return true;
      case null:
        return false;
    }
  }

  Future<_Conflict?> _askAboutName(ProductEntry existing) {
    final l10n = AppLocalizations.of(context);
    return _ask(
      title: l10n.nameExistsTitle,
      text: _isNew
          ? l10n.nameExistsText(existing.name)
          : l10n.nameExistsRenameText(existing.name),
      open: _isNew ? l10n.nameExistsOpen : l10n.nameExistsRenameOpen,
      proceed: _isNew ? l10n.nameExistsCreate : l10n.nameExistsRename,
    );
  }

  Future<_Conflict?> _askAboutDeleted(ProductEntry deleted) {
    final l10n = AppLocalizations.of(context);
    return _ask(
      title: l10n.nameDeletedTitle,
      text: l10n.nameDeletedText(deleted.name),
      open: l10n.restore,
      proceed: l10n.nameDeletedCreate,
    );
  }

  /// Opens the restored product. The input of this form is dropped, as
  /// announced.
  Future<void> _restoreInstead(String productId) async {
    if (!mounted) return;
    try {
      await widget.products.restore(productId);
    } catch (_) {
      if (mounted) {
        _showMessage(AppLocalizations.of(context).productNotSaved);
      }
      return;
    }
    await widget.onChosen?.call(productId);
    _replaceWith(productId, scannedEan: widget.scannedEan);
  }

  Future<_Conflict?> _ask({
    required String title,
    required String text,
    required String open,
    required String proceed,
  }) => showDialog<_Conflict>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppLocalizations.of(context).cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_Conflict.proceed),
          child: Text(proceed),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_Conflict.open),
          child: Text(open),
        ),
      ],
    ),
  );

  /// A [scannedEan] is handed over, so that it can be saved there.
  void _replaceWith(String productId, {String? scannedEan}) {
    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushReplacement(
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
  }

  Future<bool> _confirmDiscard() async =>
      await confirmDiscard(context) && mounted;

  Future<void> _leaveChanged() async {
    if (_isBusy) return;
    if (await _confirmDiscard() && mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (_isBusy) return;
    if (_isUnsaved && !await _confirmDiscard()) return;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final products = widget.products;
    final id = widget.productId!;
    final name = _original!.name;
    setState(() => _isBusy = true);
    try {
      await products.delete(id);
    } on ProductInUseException catch (error) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      return _showInUse(name, error);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      return _showMessage(l10n.productNotDeleted);
    }
    if (mounted) navigator.pop();
    showUndoSnackBar(
      messenger,
      text: l10n.productDeleted(name),
      undoLabel: l10n.undo,
      onUndo: () async {
        try {
          await products.restore(id);
        } catch (_) {
          messenger.showSnackBar(SnackBar(content: Text(l10n.productNotSaved)));
        }
      },
    );
  }

  Future<void> _showInUse(String name, ProductInUseException error) {
    final l10n = AppLocalizations.of(context);
    final places = [for (final place in error.places) place.label(l10n)];
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.productInUseTitle),
        content: Text(l10n.productInUseText(name, places.join(', '))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }

  void _showMessage(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Whether leaving the page would lose input, including a typed EAN.
  bool get _isUnsaved => _hasChanges || _ean.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope<Object?>(
      canPop: !_isUnsaved && !_isBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leaveChanged());
      },
      child: PageShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _save,
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).maybePop(),
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(_isNew ? l10n.productNew : l10n.productEdit),
            actions: [
              TextButton(
                onPressed: _original == null || _isBusy ? null : _save,
                child: Text(l10n.save),
              ),
            ],
          ),
          body: _isMissing || _hasLoadError
              ? EmptyState(
                  icon: Icons.error_outline,
                  text: _isMissing ? l10n.productMissing : l10n.loadFailed,
                )
              : _original == null
              ? const SizedBox()
              : _fields(l10n),
        ),
      ),
    );
  }

  Widget _fields(AppLocalizations l10n) => SafeArea(
    child: SingleChildScrollView(
      physics: KeyboardDismisser.scrollPhysics,
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                Center(
                  child: ProductImage(
                    url: _imageUrl,
                    category: _category,
                    size: 96,
                  ),
                ),
                ?_lookupInfo(l10n),
                TextFormField(
                  controller: _name,
                  focusNode: _nameFocus,
                  autofocus: _isNew && widget.scannedEan == null,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(labelText: l10n.productName),
                  validator: (text) {
                    final name = normalizeName(text ?? '');
                    if (name.isEmpty) return l10n.nameMissing;
                    if (isNameTooLong(name)) {
                      return l10n.nameTooLong(maxNameLength);
                    }
                    return null;
                  },
                ),
                DropdownButtonFormField<String?>(
                  initialValue: _category,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.productCategory),
                  items: [
                    DropdownMenuItem(
                      child: Text(
                        categoryLabel(l10n, null),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    for (final category in ProductCategory.values)
                      DropdownMenuItem(
                        value: category.code,
                        child: Text(
                          category.label(l10n),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (_original!.category case final code?
                        when ProductCategory.tryParse(code) == null)
                      DropdownMenuItem(
                        value: code,
                        child: Text(
                          categoryLabel(l10n, code),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _category = value),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _unit,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.productUnit),
                  items: unitItems(l10n, _original!.unit),
                  onChanged: (value) => _selectUnit(value!),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 16,
                  children: [
                    Expanded(
                      child: _quantityField(
                        l10n,
                        controller: _packageQuantity,
                        label: l10n.productPackage,
                        hint: l10n.productPackageHint,
                      ),
                    ),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _packageUnit,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: l10n.productPackageUnit,
                          errorMaxLines: 3,
                        ),
                        items: [
                          DropdownMenuItem(child: Text(l10n.none)),
                          ...unitItems(l10n, _original!.packageUnit),
                        ],
                        validator: (value) =>
                            value == null &&
                                _packageQuantity.text.trim().isNotEmpty
                            ? l10n.unitMissing
                            : null,
                        onChanged: (value) =>
                            setState(() => _packageUnit = value),
                      ),
                    ),
                  ],
                ),
                _eanFields(l10n),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.productStocked),
                  value: _isStocked,
                  onChanged: (value) => setState(() => _isStocked = value),
                ),
                if (_isStocked) ...[
                  _quantityField(
                    l10n,
                    controller: _minStock,
                    label: l10n.productMinStock,
                    suffix: unitLabel(l10n, _unit),
                  ),
                  _quantityField(
                    l10n,
                    controller: _maxStock,
                    label: l10n.productMaxStock,
                    suffix: unitLabel(l10n, _unit),
                    check: (maxStock) {
                      final minStock = parseQuantity(
                        _minStock.text,
                        l10n.localeName,
                      ).value;
                      return minStock != null && maxStock < minStock
                          ? l10n.maxStockTooSmall
                          : null;
                    },
                  ),
                  _locationField(l10n),
                ],
                if (!_isNew)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: _isBusy ? null : _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l10n.delete),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// State of the search, and the source of the data (B-43, B-44).
  Widget? _lookupInfo(AppLocalizations l10n) {
    final result = _lookup;
    final source = switch (result) {
      LookupFound(:final suggestion) => suggestion.sourceUrl,
      _ => openFoodFactsPageOf(_imageUrl),
    };
    final text = switch (result) {
      _ when _isSearching => l10n.lookupRunning,
      null => source == null ? null : l10n.lookupFound,
      LookupFound() => l10n.lookupFound,
      LookupUnknown() => l10n.lookupUnknown,
      LookupOffline() => l10n.lookupOffline,
      LookupTimeout() => l10n.lookupTimeout,
      LookupBusy() => l10n.lookupBusy,
      LookupFailed() => l10n.lookupFailed,
    };
    if (text == null) return null;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Semantics(liveRegion: true, child: Text(text)),
            if (source != null)
              LinkButton(url: source, label: l10n.lookupSource),
            if (result is LookupUnknown)
              LinkButton(
                url: Links.webSearch(widget.scannedEan!),
                label: l10n.searchInternet,
              ),
          ],
        ),
      ),
    );
  }

  Widget _quantityField(
    AppLocalizations l10n, {
    required TextEditingController controller,
    required String label,
    String? hint,
    String? suffix,
    String? Function(int quantity)? check,
  }) => TextFormField(
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: suffix,
      errorMaxLines: 3,
    ),
    validator: (text) {
      final (:value, :error) = parseQuantity(text ?? '', l10n.localeName);
      if (value != null) return check?.call(value);
      // No quantity is required.
      return error == QuantityError.empty ? null : error!.label(l10n);
    },
  );

  Widget _eanFields(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      TextField(
        controller: _ean,
        focusNode: _eanFocus,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: l10n.productEan,
          errorText: _eanError?.label(l10n),
          errorMaxLines: 3,
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: _scan,
                tooltip: l10n.scan,
                icon: const Icon(Icons.barcode_reader),
              ),
              IconButton(
                onPressed: _addEan,
                tooltip: l10n.eanAdd,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        onChanged: (_) => _eanError = null,
        // Keeps the focus for the next EAN.
        onEditingComplete: () {},
        onSubmitted: (_) => _addEan(),
      ),
      if (_eans.isNotEmpty)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final ean in _eans)
              InputChip(
                key: ValueKey(ean),
                label: Text(ean),
                onDeleted: () => setState(() => _eans.remove(ean)),
                deleteButtonTooltipMessage: l10n.eanRemove(ean),
              ),
          ],
        ),
    ],
  );

  Widget _locationField(AppLocalizations l10n) => StreamBuilder(
    stream: _locations,
    builder: (context, snapshot) {
      final locations = snapshot.data;
      if (locations == null) return const SizedBox();
      return DropdownButtonFormField<String?>(
        initialValue: _locationId,
        isExpanded: true,
        decoration: InputDecoration(labelText: l10n.productLocation),
        items: [
          DropdownMenuItem(child: Text(l10n.none)),
          for (final location in locations)
            DropdownMenuItem(
              value: location.id,
              child: Text(location.label(l10n)),
            ),
          // Deleted, or created on another device.
          if (_locationId case final id?
              when locations.every((location) => location.id != id))
            DropdownMenuItem(value: id, child: Text(l10n.locationUnknown)),
        ],
        onChanged: (value) => setState(() => _locationId = value),
      );
    },
  );
}
