import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/names.dart';
import '../../core/quantity.dart';
import '../../core/widgets/discard_dialog.dart';
import '../../core/widgets/keyboard_dismisser.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../../data/repositories/product_repository.dart';
import '../../data/repositories/shopping_item.dart';
import '../../data/repositories/shopping_repository.dart';
import '../../data/repositories/storage_location_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../products/product_form_page.dart';

/// Details of an entry of the shopping list (B-16). Returns true if the entry
/// was deleted.
class ShoppingItemPage extends StatefulWidget {
  const ShoppingItemPage({
    super.key,
    required this.itemId,
    required this.shopping,
    required this.products,
    required this.locations,
  });

  final String itemId;
  final ShoppingRepository shopping;
  final ProductRepository products;
  final StorageLocationRepository locations;

  @override
  State<ShoppingItemPage> createState() => _ShoppingItemPageState();
}

class _ShoppingItemPageState extends State<ShoppingItemPage> {
  final GlobalKey<FormState> _form = GlobalKey();
  final TextEditingController _text = TextEditingController();
  final TextEditingController _quantity = TextEditingController();
  final TextEditingController _note = TextEditingController();
  String _unit = '';
  late final StreamSubscription<ShoppingEntry?> _subscription;

  /// As stored by now. Null if it is not on the list any more.
  ShoppingEntry? _entry;
  bool _isLoaded = false;
  bool _hasLoadError = false;

  /// As it was when the page was opened. Input is compared with it.
  ShoppingDraft? _original;
  bool _isBusy = false;

  /// Language the page was last shown in.
  String? _locale;
  String _initialQuantity = '';

  /// Whether the fields show errors, which then have to be translated.
  bool _isValidated = false;

  bool get _isUnsaved {
    final original = _original;
    return original != null &&
        // Without text once there is a product.
        (_entry?.productId == null && _text.text != (original.text ?? '') ||
            _quantity.text != _initialQuantity ||
            _unit != original.unit ||
            _note.text != (original.note ?? ''));
  }

  @override
  void initState() {
    super.initState();
    for (final controller in [_text, _quantity, _note]) {
      controller.addListener(_onInput);
    }
    _subscription = widget.shopping
        .watchEntry(widget.itemId)
        .listen(_onEntry, onError: (_) => setState(() => _hasLoadError = true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = AppLocalizations.of(context).localeName;
    if (locale == _locale) return;
    final isFirst = _locale == null;
    _locale = locale;
    // The fields cannot change while they are being built.
    if (!isFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _translate(locale));
    }
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    for (final controller in [_text, _quantity, _note]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onInput() => setState(() {});

  void _onEntry(ShoppingEntry? entry) {
    setState(() {
      _isLoaded = true;
      _entry = entry;
    });
    // Later changes must not replace the input.
    if (entry == null || _original != null) return;
    final original = _original = ShoppingDraft.of(entry);
    _unit = original.unit;
    _initialQuantity = formatQuantity(original.quantity, _locale!);
    _text.text = original.text ?? '';
    _quantity.text = _initialQuantity;
    _note.text = original.note ?? '';
  }

  /// Shows an untouched quantity and visible errors in the new language.
  void _translate(String locale) {
    final original = _original;
    if (!mounted || original == null || locale != _locale) return;
    final isUntouched = _quantity.text == _initialQuantity;
    _initialQuantity = formatQuantity(original.quantity, locale);
    if (isUntouched) _quantity.text = _initialQuantity;
    if (_isValidated) _form.currentState?.validate();
  }

  void _showMessage(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Runs a change of the database. Returns whether it worked.
  Future<bool> _run(Future<void> Function() action) async {
    setState(() => _isBusy = true);
    var isDone = true;
    try {
      await action();
    } catch (_) {
      isDone = false;
    }
    if (!mounted) return false;
    setState(() => _isBusy = false);
    if (!isDone) _showMessage(AppLocalizations.of(context).itemNotSaved);
    return isDone;
  }

  Future<void> _save() async {
    final form = _form.currentState;
    if (_isBusy || form == null) return;
    final isValid = form.validate();
    _isValidated = !isValid;
    if (!isValid) return;
    final draft = ShoppingDraft(
      text: _original!.text == null ? null : normalizeName(_text.text),
      quantity: parseQuantity(_quantity.text, _locale!).value!,
      unit: _unit,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
    final isSaved = await _run(
      () => widget.shopping.update(
        widget.itemId,
        original: _original!,
        draft: draft,
      ),
    );
    if (isSaved && mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (_isBusy || _isUnsaved && !await confirmDiscard(context)) return;
    if (!mounted) return;
    var isDeleted = false;
    final isDone = await _run(
      () async => isDeleted = await widget.shopping.delete(widget.itemId),
    );
    if (isDone && mounted) Navigator.of(context).pop(isDeleted);
  }

  Future<void> _leaveChanged() async {
    if (_isBusy) return;
    if (await confirmDiscard(context) && mounted) Navigator.of(context).pop();
  }

  /// Opens the product of the entry, or a new one for it (F-25).
  void _openProduct([String? productId]) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductFormPage(
          products: widget.products,
          locations: widget.locations,
          productId: productId,
          initialName: productId == null ? normalizeName(_text.text) : '',
          onChosen: productId == null ? _link : null,
        ),
      ),
    ),
  );

  Future<void> _link(String productId) =>
      _run(() => widget.shopping.linkProduct(widget.itemId, productId));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entry = _entry;
    return PopScope<Object?>(
      canPop: entry == null || !_isUnsaved && !_isBusy,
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
            title: Text(l10n.itemDetails),
            actions: [
              TextButton(
                onPressed: entry == null || _isBusy ? null : _save,
                child: Text(l10n.save),
              ),
            ],
          ),
          body: switch (entry) {
            _ when _hasLoadError => EmptyState(
              icon: Icons.error_outline,
              text: l10n.loadFailed,
            ),
            null when _isLoaded => EmptyState(
              icon: Icons.error_outline,
              text: l10n.itemMissing,
            ),
            null => const SizedBox(),
            final entry => _fields(l10n, entry),
          },
        ),
      ),
    );
  }

  Widget _fields(AppLocalizations l10n, ShoppingEntry entry) => SafeArea(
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
                if (entry.productId == null) ...[
                  TextFormField(
                    controller: _text,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(labelText: l10n.itemText),
                    validator: (text) {
                      final name = normalizeName(text ?? '');
                      if (name.isEmpty) return l10n.itemTextMissing;
                      if (isNameTooLong(name)) {
                        return l10n.nameTooLong(maxNameLength);
                      }
                      return null;
                    },
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: _isBusy ? null : _openProduct,
                      icon: const Icon(Icons.add),
                      label: Text(l10n.createProduct),
                    ),
                  ),
                ] else
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entryName(l10n, entry)),
                    subtitle: entry.hasProduct ? Text(l10n.openProduct) : null,
                    trailing: entry.hasProduct
                        ? const Icon(Icons.chevron_right)
                        : null,
                    onTap: entry.hasProduct
                        ? () => _openProduct(entry.productId)
                        : null,
                  ),
                TextFormField(
                  controller: _quantity,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: l10n.itemQuantity,
                    errorMaxLines: 3,
                  ),
                  validator: (text) {
                    final (:value, :error) = parseQuantity(
                      text ?? '',
                      l10n.localeName,
                    );
                    return value == 0
                        ? l10n.itemQuantityZero
                        : error?.label(l10n);
                  },
                ),
                DropdownButtonFormField<String>(
                  initialValue: _unit,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.productUnit),
                  items: unitItems(l10n, _original!.unit),
                  onChanged: (unit) => setState(() => _unit = unit!),
                ),
                TextFormField(
                  controller: _note,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 1,
                  maxLines: 6,
                  decoration: InputDecoration(labelText: l10n.itemNote),
                  validator: (text) =>
                      (text ?? '').trim().runes.length > maxNoteLength
                      ? l10n.nameTooLong(maxNoteLength)
                      : null,
                ),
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
}
