import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/repositories/settings_repository.dart';
import '../l10n/app_localizations.dart';
import '../network/discovery/discovery_controller.dart';
import '../network/signaling/connect_policy.dart';
import 'app_theme.dart';
import 'home_page.dart';

/// Root widget. Ties the discovery to the app lifecycle (S-34) and to the
/// stored settings.
class FoodStorageApp extends StatefulWidget {
  const FoodStorageApp({
    super.key,
    required this.controller,
    required this.settings,
  });

  final DiscoveryController controller;
  final SettingsRepository settings;

  @override
  State<FoodStorageApp> createState() => _FoodStorageAppState();
}

class _FoodStorageAppState extends State<FoodStorageApp>
    with WidgetsBindingObserver {
  late final StreamSubscription<ConnectMode> _connectMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectMode = widget.settings.watchConnectMode().listen(
      (mode) => widget.controller.connectMode = mode,
    );
    widget.controller.resume();
  }

  @override
  void dispose() {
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
  Widget build(BuildContext context) => MaterialApp(
    title: appTitle,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: lightTheme,
    darkTheme: darkTheme,
    home: HomePage(controller: widget.controller, settings: widget.settings),
  );
}
