import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../data/repositories/settings_repository.dart';
import '../../l10n/app_localizations.dart';

/// Whether this device loads pictures from the internet (B-31).
class LoadImagesTile extends StatelessWidget {
  const LoadImagesTile({super.key, required this.settings});

  final SettingsRepository settings;

  Future<void> _save(BuildContext context, bool value) async {
    final messenger = ScaffoldMessenger.of(context);
    final errorText = AppLocalizations.of(context).settingNotSaved;
    try {
      await settings.setLoadImages(value);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
    }
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
    title: Text(AppLocalizations.of(context).loadImages),
    value: AppServicesScope.of(context).mayLoadImages,
    onChanged: (value) => _save(context, value),
  );
}
