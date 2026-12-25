import 'package:material_ui/material_ui.dart';

import '../../app/app_version.dart';
import '../../data/repositories/settings_repository.dart';
import '../../network/discovery/discovery_controller.dart';
import '../diagnostics/diagnostics_page.dart';
import 'connect_mode_tile.dart';

/// Household. In stage 2 only settings and the link to the diagnostics (B-54).
class HouseholdPage extends StatelessWidget {
  const HouseholdPage({
    super.key,
    required this.controller,
    required this.settings,
  });

  final DiscoveryController controller;
  final SettingsRepository settings;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Haushalt')),
    body: ListView(
      children: [
        ConnectModeTile(settings: settings),
        const ListTile(title: Text('App-Version'), subtitle: Text(appVersion)),
        ListTile(
          title: const Text('Diagnose'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  DiagnosticsPage(controller: controller, settings: settings),
            ),
          ),
        ),
      ],
    ),
  );
}
