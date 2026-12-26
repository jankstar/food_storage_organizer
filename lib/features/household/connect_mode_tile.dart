import 'package:material_ui/material_ui.dart';

import '../../data/repositories/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../../network/signaling/connect_policy.dart';
import 'setting_choice_tile.dart';

/// Selects when this device connects on its own (B-76).
class ConnectModeTile extends StatelessWidget {
  const ConnectModeTile({super.key, required this.settings});

  final SettingsRepository settings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingChoiceTile(
      title: l10n.connectMode,
      values: ConnectMode.values,
      label: (mode) => mode.label(l10n),
      watch: settings.watchConnectMode,
      save: settings.setConnectMode,
    );
  }
}
