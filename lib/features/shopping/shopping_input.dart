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

/// What the field on the shopping list is for (B-27).
enum ShoppingMode { add, search }

/// Field for new entries with suggestions, which cover the list below (B-10),
/// or for searching this list (B-27).
class ShoppingInput extends StatefulWidget {
  const ShoppingInput({
    super.key,
    required this.products,
    required this.mode,
    required this.onMode,
    required this.controller,
    required this.onChanged,
    required this.focusNode,
    required this.onText,
    required this.onProduct,
    required this.builder,
  });

  final ProductRepository products;
  final ShoppingMode mode;
  final ValueChanged<ShoppingMode> onMode;
  final TextEditingController controller;

  /// After every change of the text, by the user or not.
  final VoidCallback onChanged;
  final FocusNode focusNode;

  /// Return whether the entry was added.
  final Future<bool> Function(String text) onText;
  final Future<bool> Function(String productId) onProduct;

  /// Builds the list. The callback puts the text that was searched for on it
  /// and changes to [ShoppingMode.add].
  final Widget Function(VoidCallback putOnList) builder;

  @override
  State<ShoppingInput> createState() => _ShoppingInputState();
}

class _ShoppingInputState extends State<ShoppingInput> {
  static const _maxSuggestions = 8;

  final List<GlobalKey> _tiles = List.generate(
    _maxSuggestions,
    (_) => GlobalKey(),
  );
  StreamSubscription<List<ProductEntry>>? _subscription;
  List<ProductEntry> _suggestions = const [];

  /// Index of the suggestion chosen with the arrow keys.
  int? _marked;
  bool _isTooLong = false;

  TextEditingController get _text => widget.controller;
  bool get _isSearching => widget.mode == ShoppingMode.search;

  @override
  void didUpdateWidget(ShoppingInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The text stays, but means something else.
    if (oldWidget.mode != widget.mode) _suggest();
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  void _onChanged() {
    setState(_suggest);
    widget.onChanged();
  }

  /// Looks for suggestions for the current text.
  void _suggest() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    final text = _text.text;
    _marked = null;
    _isTooLong = false;
    if (_isSearching || text.trim().isEmpty) {
      _suggestions = const [];
      return;
    }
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
    if (_isSearching) return;
    if (_marked case final marked? when marked < _suggestions.length) {
      return _add(() => widget.onProduct(_suggestions[marked].id));
    }
    _addText();
    widget.focusNode.requestFocus();
  }

  void _addText() {
    final text = normalizeName(_text.text);
    if (isNameTooLong(text)) {
      setState(() => _isTooLong = true);
    } else if (text.isNotEmpty) {
      _add(() => widget.onText(text));
    }
  }

  /// "Done" on the keyboard. Never adds anything while searching.
  void _onDone() {
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        (_isSearching || _text.text.trim().isEmpty)) {
      return widget.focusNode.unfocus();
    }
    _submit();
  }

  /// Empties the field at once, so that a second press adds nothing twice.
  void _add(Future<bool> Function() action) {
    final text = _text.text;
    // Evaluated before the suggestions are gone.
    final result = action();
    _clear();
    if (_isSearching) widget.onMode(ShoppingMode.add);
    widget.focusNode.requestFocus();
    unawaited(
      result.then((isAdded) {
        if (isAdded || !mounted || _text.text.isNotEmpty) return;
        _text.text = text;
        _onChanged();
      }),
    );
  }

  void _clear() {
    _text.clear();
    _onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          ConstrainedBox(
            // Leaves something of the list with large text and the keyboard.
            constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.7),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                spacing: 8,
                children: [_modes(l10n), _field(context, l10n)],
              ),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: widget.builder(_addText)),
                if (_suggestions.isNotEmpty) _list(l10n),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// On the Mac, a click also puts the cursor into the field, even on the
  /// current mode. On the iPhone that would open the keyboard.
  void _onModes(Set<ShoppingMode> modes) {
    if (modes.isNotEmpty) widget.onMode(modes.single);
    if (_isMac) widget.focusNode.requestFocus();
  }

  bool get _isMac => defaultTargetPlatform == TargetPlatform.macOS;

  // Belongs to the field, so that the keyboard stays as it is.
  Widget _modes(AppLocalizations l10n) => TextFieldTapRegion(
    child: SegmentedButton(
      expandedInsets: EdgeInsets.zero,
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: ShoppingMode.add,
          icon: const Icon(Icons.playlist_add),
          label: Text(l10n.shoppingModeAdd),
        ),
        ButtonSegment(
          value: ShoppingMode.search,
          icon: const Icon(Icons.search),
          label: Text(l10n.shoppingModeSearch),
        ),
      ],
      selected: {widget.mode},
      // Otherwise a click on the current mode is not reported.
      emptySelectionAllowed: _isMac,
      onSelectionChanged: _onModes,
    ),
  );

  Widget _field(BuildContext context, AppLocalizations l10n) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _onKey,
    child: TextField(
      controller: _text,
      focusNode: widget.focusNode,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: _isSearching ? l10n.shoppingSearch : l10n.shoppingInput,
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
            if (_isSearching)
              IconButton(
                key: const ValueKey(Icons.clear),
                onPressed: _text.text.isEmpty ? null : _clear,
                tooltip: l10n.searchClear,
                icon: const Icon(Icons.clear),
              )
            else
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
  );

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
