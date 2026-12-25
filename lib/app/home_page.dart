import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repositories/settings_repository.dart';
import '../features/household/household_page.dart';
import '../features/products/products_page.dart';
import '../features/shopping/shopping_page.dart';
import '../l10n/app_localizations.dart';
import '../network/discovery/discovery_controller.dart';

/// Areas of the app (B-01). Storage follows in stage 4.
enum HomeArea {
  shopping(Icons.shopping_cart_outlined, Icons.shopping_cart),
  products(Icons.category_outlined, Icons.category),
  household(Icons.home_outlined, Icons.home);

  const HomeArea(this.icon, this.selectedIcon);

  final IconData icon;
  final IconData selectedIcon;

  String label(AppLocalizations l10n) => switch (this) {
    shopping => l10n.areaShopping,
    products => l10n.areaProducts,
    household => l10n.areaHousehold,
  };
}

/// Switches between the areas, with a bar at the bottom on the iPhone and a
/// sidebar on the Mac.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller, required this.settings});

  final DiscoveryController controller;
  final SettingsRepository settings;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _digits = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
  ];

  /// Every area has its own pages, which stay while another one is shown.
  final Map<HomeArea, GlobalKey<NavigatorState>> _navigators = {
    for (final area in HomeArea.values) area: GlobalKey(),
  };
  HomeArea _area = HomeArea.shopping;

  bool get _isMac => defaultTargetPlatform == TargetPlatform.macOS;

  @override
  void initState() {
    super.initState();
    // Works no matter which widget has the focus.
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (!_isMac ||
        event is! KeyDownEvent ||
        !keyboard.isMetaPressed ||
        keyboard.isShiftPressed ||
        keyboard.isAltPressed ||
        keyboard.isControlPressed) {
      return false;
    }
    final index = _digits.indexOf(event.logicalKey);
    // Not behind an open dialog.
    if (index < 0 || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    setState(() => _area = HomeArea.values[index]);
    return true;
  }

  void _select(int index) {
    final area = HomeArea.values[index];
    if (area == _area) {
      // Selecting the current area leads back to its first page.
      _navigators[area]!.currentState?.popUntil((route) => route.isFirst);
    } else {
      setState(() => _area = area);
    }
  }

  Widget _pageOf(HomeArea area) => switch (area) {
    HomeArea.shopping => const ShoppingPage(),
    HomeArea.products => const ProductsPage(),
    HomeArea.household => HouseholdPage(
      controller: widget.controller,
      settings: widget.settings,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pages = IndexedStack(
      index: _area.index,
      children: [
        for (final area in HomeArea.values)
          Navigator(
            key: _navigators[area],
            onGenerateRoute: (_) =>
                MaterialPageRoute<void>(builder: (_) => _pageOf(area)),
          ),
      ],
    );
    if (!_isMac) {
      return Scaffold(
        body: pages,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _area.index,
          onDestinationSelected: _select,
          destinations: [
            for (final area in HomeArea.values)
              NavigationDestination(
                icon: Icon(area.icon),
                selectedIcon: Icon(area.selectedIcon),
                label: area.label(l10n),
              ),
          ],
        ),
      );
    }
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: true,
            minExtendedWidth: 180,
            selectedIndex: _area.index,
            onDestinationSelected: _select,
            destinations: [
              for (final area in HomeArea.values)
                NavigationRailDestination(
                  icon: Icon(area.icon),
                  selectedIcon: Icon(area.selectedIcon),
                  label: Text(area.label(l10n)),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: pages),
        ],
      ),
    );
  }
}
