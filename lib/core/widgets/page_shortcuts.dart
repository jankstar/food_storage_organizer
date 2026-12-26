import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keyboard shortcuts of a page on the Mac. They work no matter which widget
/// has the focus, but only while the page is visible and on top.
class PageShortcuts extends StatefulWidget {
  const PageShortcuts({super.key, required this.bindings, required this.child});

  final Map<ShortcutActivator, VoidCallback> bindings;
  final Widget child;

  @override
  State<PageShortcuts> createState() => _PageShortcutsState();
}

class _PageShortcutsState extends State<PageShortcuts> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool get _isOnTop {
    if (!Visibility.of(context)) return false;
    // Dialogs lie above the page that contains the navigator of the area.
    final outer = Navigator.of(context).context;
    return (ModalRoute.of(context)?.isCurrent ?? true) &&
        (ModalRoute.of(outer)?.isCurrent ?? true);
  }

  bool _onKey(KeyEvent event) {
    if (defaultTargetPlatform != TargetPlatform.macOS ||
        event is! KeyDownEvent) {
      return false;
    }
    for (final MapEntry(key: activator, value: callback)
        in widget.bindings.entries) {
      if (activator.accepts(event, HardwareKeyboard.instance)) {
        if (!_isOnTop) return false;
        callback();
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
