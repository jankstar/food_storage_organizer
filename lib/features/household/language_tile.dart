import 'package:material_ui/material_ui.dart';

import '../../core/app_language.dart';
import '../../data/repositories/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import 'setting_choice_tile.dart';

/// Selects the language of the app on this device (B-07).
class LanguageTile extends StatelessWidget {
  const LanguageTile({super.key, required this.settings});

  final SettingsRepository settings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingChoiceTile(
      title: l10n.language,
      values: AppLanguage.values,
      label: (language) => language.label(l10n),
      watch: settings.watchLanguage,
      save: settings.setLanguage,
    );
  }
}
