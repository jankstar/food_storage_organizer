import 'package:material_ui/material_ui.dart';

import '../../data/repositories/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../../network/signaling/connect_policy.dart';

/// Selects when this device connects on its own (B-76).
class ConnectModeTile extends StatefulWidget {
  const ConnectModeTile({super.key, required this.settings});

  final SettingsRepository settings;

  @override
  State<ConnectModeTile> createState() => _ConnectModeTileState();
}

class _ConnectModeTileState extends State<ConnectModeTile> {
  late final Stream<ConnectMode> _mode = widget.settings.watchConnectMode();

  Future<void> _select(ConnectMode mode) async {
    final messenger = ScaffoldMessenger.of(context);
    final errorText = AppLocalizations.of(context).settingNotSaved;
    try {
      await widget.settings.setConnectMode(mode);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(AppLocalizations.of(context).connectMode),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: StreamBuilder(
          stream: _mode,
          builder: (context, snapshot) => SegmentedButton<ConnectMode>(
            segments: [
              for (final mode in ConnectMode.values)
                ButtonSegment(
                  value: mode,
                  label: Text(mode.label(AppLocalizations.of(context))),
                ),
            ],
            // Nothing is selected until the stored value is there.
            emptySelectionAllowed: !snapshot.hasData,
            selected: {?snapshot.data},
            onSelectionChanged: (selection) => _select(selection.single),
          ),
        ),
      ),
    ),
  );
}
