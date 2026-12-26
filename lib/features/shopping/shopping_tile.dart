import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/shopping_item.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../products/product_image.dart';

/// What can be done with an entry of the list. All of it works by touch, menu,
/// keyboard and VoiceOver (B-03).
abstract interface class ShoppingActions {
  void open(ShoppingEntry entry);
  Future<void> toggleCart(ShoppingEntry entry);
  void delete(ShoppingEntry entry);

  /// After the entry was swiped away, so it must not be shown any more.
  void deleteSwiped(ShoppingEntry entry);
  void changeByStep(ShoppingEntry entry, {required bool isIncrease});

  /// Called before an entry with the focus moves or disappears.
  void moveFocus(ShoppingEntry entry);

  void register(String id, FocusNode node);
  void unregister(String id, FocusNode node);
}

/// One entry of the shopping list.
class ShoppingTile extends StatefulWidget {
  const ShoppingTile({super.key, required this.entry, required this.actions});

  final ShoppingEntry entry;
  final ShoppingActions actions;

  @override
  State<ShoppingTile> createState() => _ShoppingTileState();
}

class _ShoppingTileState extends State<ShoppingTile> {
  late final FocusNode _focus = FocusNode(debugLabel: widget.entry.id);

  ShoppingEntry get _entry => widget.entry;
  ShoppingActions get _actions => widget.actions;

  @override
  void initState() {
    super.initState();
    _actions.register(_entry.id, _focus);
  }

  @override
  void dispose() {
    _actions.unregister(_entry.id, _focus);
    _focus.dispose();
    super.dispose();
  }

  /// Only while the entry itself is marked, so never while typing (B-17).
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent || !_focus.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.space:
        _actions.moveFocus(_entry);
        _actions.toggleCart(_entry);
      case LogicalKeyboardKey.backspace || LogicalKeyboardKey.delete:
        _actions.moveFocus(_entry);
        _actions.delete(_entry);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Future<void> _showMenu(Offset position) async {
    final l10n = AppLocalizations.of(context);
    final overlay = Overlay.of(context).context.findRenderObject()!;
    final action = await showMenu<VoidCallback>(
      context: context,
      position: RelativeRect.fromRect(
        (overlay as RenderBox).globalToLocal(position) & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: () => _actions.toggleCart(_entry),
          child: Text(_cartLabel(l10n)),
        ),
        PopupMenuItem(
          value: () => _actions.open(_entry),
          child: Text(l10n.itemDetails),
        ),
        PopupMenuItem(
          value: () => _actions.delete(_entry),
          child: Text(l10n.delete),
        ),
      ],
    );
    if (mounted) action?.call();
  }

  String _cartLabel(AppLocalizations l10n) =>
      _entry.isInCart ? l10n.toList : l10n.toCart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(_entry.id),
      background: _Background(
        alignment: AlignmentDirectional.centerStart,
        icon: _entry.isInCart ? Icons.undo : Icons.shopping_cart,
        color: colors.primaryContainer,
        iconColor: colors.onPrimaryContainer,
      ),
      secondaryBackground: _Background(
        alignment: AlignmentDirectional.centerEnd,
        icon: Icons.delete,
        color: colors.errorContainer,
        iconColor: colors.onErrorContainer,
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) return true;
        await _actions.toggleCart(_entry);
        // It stays on the page, in another section.
        return false;
      },
      onDismissed: (_) => _actions.deleteSwiped(_entry),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: Semantics(
          label: [
            entryName(l10n, _entry),
            quantityLabel(l10n, _entry.quantity, _entry.unit),
            ?_entry.note,
          ].join(', '),
          customSemanticsActions: {
            CustomSemanticsAction(label: _cartLabel(l10n)): () =>
                _actions.toggleCart(_entry),
            CustomSemanticsAction(label: l10n.delete): () =>
                _actions.delete(_entry),
          },
          child: GestureDetector(
            // The actions are there without the menu.
            excludeFromSemantics: true,
            onSecondaryTapUp: (details) => _showMenu(details.globalPosition),
            onLongPressStart: (details) => _showMenu(details.globalPosition),
            child: _tile(l10n),
          ),
        ),
      ),
    );
  }

  Widget _tile(AppLocalizations l10n) {
    final name = entryName(l10n, _entry);
    return ListTile(
      focusNode: _focus,
      // Leaves room for the name on the iPhone.
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      horizontalTitleGap: 12,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(
            value: _entry.isInCart,
            onChanged: (_) => _actions.toggleCart(_entry),
            semanticLabel: '${_cartLabel(l10n)}: $name',
          ),
          ProductImage(url: _entry.imageUrl, category: _entry.category),
        ],
      ),
      // Read as part of the whole entry.
      title: ExcludeSemantics(child: Text(name)),
      subtitle: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(quantityLabel(l10n, _entry.quantity, _entry.unit)),
            if (_entry.note case final note?)
              Text(note, maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
      trailing: _entry.isInCart
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: _entry.canDecrease
                      ? () => _actions.changeByStep(_entry, isIncrease: false)
                      : null,
                  tooltip: l10n.quantityLess,
                  icon: const Icon(Icons.remove),
                ),
                IconButton(
                  onPressed: () =>
                      _actions.changeByStep(_entry, isIncrease: true),
                  tooltip: l10n.quantityMore,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
      onTap: () => _actions.open(_entry),
    );
  }
}

class _Background extends StatelessWidget {
  const _Background({
    required this.alignment,
    required this.icon,
    required this.color,
    required this.iconColor,
  });

  final AlignmentGeometry alignment;
  final IconData icon;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: color,
    child: Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Icon(icon, color: iconColor),
      ),
    ),
  );
}
