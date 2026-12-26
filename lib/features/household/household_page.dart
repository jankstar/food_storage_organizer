import 'package:material_ui/material_ui.dart';

import '../../app/app_version.dart';
import '../../data/repositories/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../network/discovery/discovery_controller.dart';
import '../diagnostics/diagnostics_page.dart';
import 'connect_mode_tile.dart';
import 'data_sources_page.dart';
import 'language_tile.dart';
import 'load_images_tile.dart';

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
    appBar: AppBar(title: Text(AppLocalizations.of(context).areaHousehold)),
    body: ListView(
      children: [
        ConnectModeTile(settings: settings),
        LanguageTile(settings: settings),
        LoadImagesTile(settings: settings),
        ListTile(
          title: Text(AppLocalizations.of(context).dataSources),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const DataSourcesPage()),
          ),
        ),
        ListTile(
          title: Text(AppLocalizations.of(context).appVersion),
          subtitle: const Text(appVersion),
        ),
        ListTile(
          title: Text(AppLocalizations.of(context).diagnostics),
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
