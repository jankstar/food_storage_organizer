import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/names.dart';
import '../../core/widgets/keyboard_dismisser.dart';
import '../../data/repositories/product.dart';
import '../../data/repositories/product_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';

/// Field for new entries with suggestions, which cover [child] (B-10).
class ShoppingInput extends StatefulWidget {
  const ShoppingInput({
    super.key,
    required this.products,
    required this.focusNode,
    required this.onText,
    required this.onProduct,
    required this.child,
  });

  final ProductRepository products;
  final FocusNode focusNode;

  /// Return whether the entry was added.
  final Future<bool> Function(String text) onText;
  final Future<bool> Function(String productId) onProduct;
  final Widget child;

  @override
  State<ShoppingInput> createState() => _ShoppingInputState();
}

class _ShoppingInputState extends State<ShoppingInput> {
  static const _maxSuggestions = 8;

  final TextEditingController _text = TextEditingController();
  final List<GlobalKey> _tiles = List.generate(
    _maxSuggestions,
    (_) => GlobalKey(),
  );
  StreamSubscription<List<ProductEntry>>? _subscription;
  List<ProductEntry> _suggestions = const [];

  /// Index of the suggestion chosen with the arrow keys.
  int? _marked;
  bool _isTooLong = false;

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _text.dispose();
    super.dispose();
  }

  void _onChanged() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    final text = _text.text;
    setState(() {
      _marked = null;
      _isTooLong = false;
      if (text.trim().isEmpty) _suggestions = const [];
    });
    if (text.trim().isEmpty) return;
    // Until the new suggestions are there, the old ones stay.
    _subscription = widget.products
        .watch(ProductFilter(text: text), limit: _maxSuggestions)
        .listen(
          (products) => setState(() {
            final marked = switch (_marked) {
              final index? => _suggestions[index].id,
              null => null,
            };
            _suggestions = products;
            // Other changes of the database must not lose the choice.
            final index = products.indexWhere((p) => p.id == marked);
            _marked = index < 0 ? null : index;
          }),
          // The text can still be added.
          onError: (_) => setState(() {
            _suggestions = const [];
            _marked = null;
          }),
        );
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent || _suggestions.isEmpty) {
      return KeyEventResult.ignored;
    }
    // Belongs to the input method, for example to choose a character.
    if (_text.value.composing.isValid && !_text.value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    final count = _suggestions.length;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        _mark(switch (_marked) {
          null => 0,
          final marked => marked + 1 < count ? marked + 1 : marked,
        });
      case LogicalKeyboardKey.arrowUp:
        // Above the first one is the text itself.
        _mark(switch (_marked) {
          null || 0 => null,
          final marked => marked - 1,
        });
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _mark(int? index) {
    setState(() => _marked = index);
    if (index == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tile = _tiles[index].currentContext;
      if (tile != null && tile.mounted) {
        unawaited(Scrollable.ensureVisible(tile, alignment: 0.5));
      }
    });
  }

  void _submit() {
    if (_marked case final marked? when marked < _suggestions.length) {
      return _add(() => widget.onProduct(_suggestions[marked].id));
    }
    final text = normalizeName(_text.text);
    if (isNameTooLong(text)) {
      setState(() => _isTooLong = true);
    } else if (text.isNotEmpty) {
      _add(() => widget.onText(text));
    }
    widget.focusNode.requestFocus();
  }

  /// "Done" on the keyboard.
  void _onDone() {
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        _text.text.trim().isEmpty) {
      return widget.focusNode.unfocus();
    }
    _submit();
  }

  /// Empties the field at once, so that a second press adds nothing twice.
  void _add(Future<bool> Function() action) {
    final text = _text.text;
    // Evaluated before the suggestions are gone.
    final result = action();
    _text.clear();
    _onChanged();
    widget.focusNode.requestFocus();
    unawaited(
      result.then((isAdded) {
        if (isAdded || !mounted || _text.text.isNotEmpty) return;
        _text.text = text;
        _onChanged();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _onKey,
            child: TextField(
              controller: _text,
              focusNode: widget.focusNode,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: l10n.shoppingInput,
                errorText: _isTooLong ? l10n.nameTooLong(maxNameLength) : null,
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (KeyboardDismisser.isKeyboardVisibleOf(context))
                      IconButton(
                        key: const ValueKey(Icons.keyboard_hide),
                        onPressed: widget.focusNode.unfocus,
                        tooltip: l10n.keyboardHide,
                        icon: const Icon(Icons.keyboard_hide),
                      ),
                    IconButton(
                      key: const ValueKey(Icons.add),
                      onPressed: _submit,
                      tooltip: l10n.shoppingAdd,
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ),
              onChanged: (_) => _onChanged(),
              // Keeps the focus for the next entry.
              onEditingComplete: () {},
              onSubmitted: (_) => _onDone(),
            ),
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: widget.child),
              if (_suggestions.isNotEmpty) _list(l10n),
            ],
          ),
        ),
      ],
    );
  }

  // Belongs to the field, so that a tap does not take its focus.
  Widget _list(AppLocalizations l10n) => TextFieldTapRegion(
    child: ExcludeFocus(
      child: Card(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        elevation: 4,
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          physics: KeyboardDismisser.scrollPhysics,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (index, product) in _suggestions.indexed)
                ListTile(
                  key: _tiles[index],
                  selected: index == _marked,
                  selectedTileColor: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                  title: Text(product.name),
                  subtitle: Text(categoryLabel(l10n, product.category)),
                  onTap: () => _add(() => widget.onProduct(product.id)),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
