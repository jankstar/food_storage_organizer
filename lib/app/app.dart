import 'package:material_ui/material_ui.dart';

import '../features/diagnostics/diagnostics_page.dart';
import '../network/discovery/discovery_controller.dart';

/// Root widget. Ties the discovery to the app lifecycle (S-34).
class FoodStorageApp extends StatefulWidget {
  const FoodStorageApp({super.key, required this.controller});

  final DiscoveryController controller;

  @override
  State<FoodStorageApp> createState() => _FoodStorageAppState();
}

class _FoodStorageAppState extends State<FoodStorageApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.resume();
  }

  @override
  void dispose() {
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
    title: 'Food Storage Organizer',
    theme: ThemeData(colorSchemeSeed: Colors.green),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.green,
      brightness: Brightness.dark,
    ),
    home: DiagnosticsPage(controller: widget.controller),
  );
}
