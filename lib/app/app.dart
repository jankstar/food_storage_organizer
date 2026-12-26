import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_language.dart';
import '../core/widgets/keyboard_dismisser.dart';
import '../data/repositories/product_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/shopping_repository.dart';
import '../data/repositories/storage_location_repository.dart';
import '../l10n/app_localizations.dart';
import '../network/discovery/discovery_controller.dart';
import '../network/signaling/connect_policy.dart';
import 'app_services.dart';
import 'app_theme.dart';
import 'home_page.dart';

/// Root widget. Ties the discovery to the app lifecycle (S-34) and to the
/// stored settings.
class FoodStorageApp extends StatefulWidget {
  const FoodStorageApp({
    super.key,
    required this.controller,
    required this.settings,
    required this.language,
    required this.shopping,
    required this.products,
    required this.locations,
    required this.services,
  });

  final DiscoveryController controller;
  final SettingsRepository settings;

  /// The stored language, so that the first frame is already right.
  final AppLanguage language;
  final ShoppingRepository shopping;
  final ProductRepository products;
  final StorageLocationRepository locations;
  final AppServices services;

  @override
  State<FoodStorageApp> createState() => _FoodStorageAppState();
}

class _FoodStorageAppState extends State<FoodStorageApp>
    with WidgetsBindingObserver {
  late final StreamSubscription<ConnectMode> _connectMode;
  late final StreamSubscription<AppLanguage> _languages;
  late final StreamSubscription<bool> _loadImages;
  late AppLanguage _language = widget.language;

  /// Off until the setting is known.
  bool _mayLoadImages = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectMode = widget.settings.watchConnectMode().listen(
      (mode) => widget.controller.connectMode = mode,
    );
    _languages = widget.settings.watchLanguage().listen(
      (language) => setState(() => _language = language),
    );
    _loadImages = widget.settings.watchLoadImages().listen(
      (value) => setState(() => _mayLoadImages = value),
    );
    widget.controller.resume();
  }

  @override
  void dispose() {
    unawaited(_loadImages.cancel());
    unawaited(_languages.cancel());
    unawaited(_connectMode.cancel());
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
        widget.controller.pause();
      case AppLifecycleState.resumed:
        widget.controller.resume();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => AppServicesScope(
    services: widget.services,
    mayLoadImages: _mayLoadImages,
    child: MaterialApp(
      title: appTitle,
      // Null follows the system.
      locale: _language == AppLanguage.system ? null : Locale(_language.code),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: lightTheme,
      darkTheme: darkTheme,
      builder: (_, child) => KeyboardDismisser(child: child!),
      home: HomePage(
        controller: widget.controller,
        settings: widget.settings,
        shopping: widget.shopping,
        products: widget.products,
        locations: widget.locations,
      ),
    ),
  );
}
