import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Closes the keyboard of the iPhone after a tap beside the text field or a
/// drag of the page (B-08). Does nothing on the Mac.
///
/// Lies above all pages. Buttons in a text field and widgets in a
/// [TextFieldTapRegion] belong to the field.
class KeyboardDismisser extends StatefulWidget {
  const KeyboardDismisser({super.key, required this.child});

  final Widget child;

  /// Whether the keyboard on the screen of the iPhone is visible. Pages cannot
  /// use [MediaQuery] for it, because [Scaffold] hides it from its body.
  static bool isKeyboardVisibleOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_KeyboardVisibility>()
          ?.isVisible ??
      false;

  /// For pages that may be shorter than the screen. On the iPhone they can be
  /// dragged nevertheless, also at a text field.
  static ScrollPhysics? get scrollPhysics =>
      defaultTargetPlatform == TargetPlatform.iOS
      ? const AlwaysScrollableScrollPhysics()
      : null;

  @override
  State<KeyboardDismisser> createState() => _KeyboardDismisserState();
}

class _KeyboardDismisserState extends State<KeyboardDismisser> {
  /// The touch that began beside the field with the focus.
  PointerDownEvent? _down;
  FocusNode? _field;

  late final Map<Type, Action<Intent>> _actions = {
    EditableTextTapOutsideIntent: CallbackAction<EditableTextTapOutsideIntent>(
      onInvoke: (intent) {
        _down = intent.pointerDownEvent;
        _field = intent.focusNode;
        return null;
      },
    ),
    // Not before the end of the tap, so that its target does not move away.
    // The target itself reacts afterwards.
    EditableTextTapUpOutsideIntent:
        CallbackAction<EditableTextTapUpOutsideIntent>(
          onInvoke: (intent) {
            if (intent.pointerUpEvent.pointer == _down?.pointer) _dismiss();
            return null;
          },
        ),
  };

  void _dismiss() {
    _field?.unfocus();
    _down = null;
    _field = null;
  }

  /// Also for pages without anything to scroll.
  void _onMove(PointerMoveEvent event) {
    final down = _down;
    if (down == null || event.pointer != down.pointer) return;
    if ((event.position - down.position).dy.abs() > kTouchSlop) _dismiss();
  }

  /// Also for drags that begin on a text field.
  bool _onScroll(ScrollUpdateNotification notification) {
    if (notification.dragDetails == null ||
        notification.metrics.axis != Axis.vertical ||
        _isInTextField(notification.context)) {
      return false;
    }
    final focus = FocusManager.instance.primaryFocus;
    if (_isInTextField(focus?.context)) focus!.unfocus();
    return false;
  }

  bool _isInTextField(BuildContext? context) =>
      context?.findAncestorWidgetOfExactType<EditableText>() != null;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return widget.child;
    return _KeyboardVisibility(
      isVisible: MediaQuery.viewInsetsOf(context).bottom > 0,
      child: Actions(
        actions: _actions,
        child: Listener(
          onPointerMove: _onMove,
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: _onScroll,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _KeyboardVisibility extends InheritedWidget {
  const _KeyboardVisibility({required this.isVisible, required super.child});

  final bool isVisible;

  @override
  bool updateShouldNotify(_KeyboardVisibility oldWidget) =>
      isVisible != oldWidget.isVisible;
}
