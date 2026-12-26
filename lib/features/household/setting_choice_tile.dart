import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Selects one of a few values of a stored setting. Takes effect at once.
class SettingChoiceTile<T extends Object> extends StatefulWidget {
  const SettingChoiceTile({
    super.key,
    required this.title,
    required this.values,
    required this.label,
    required this.watch,
    required this.save,
  });

  final String title;
  final List<T> values;
  final String Function(T value) label;

  /// Called once. Reports the stored value, then every change.
  final Stream<T> Function() watch;
  final Future<void> Function(T value) save;

  @override
  State<SettingChoiceTile<T>> createState() => _SettingChoiceTileState<T>();
}

class _SettingChoiceTileState<T extends Object>
    extends State<SettingChoiceTile<T>> {
  late final Stream<T> _value = widget.watch();

  Future<void> _select(T value) async {
    final messenger = ScaffoldMessenger.of(context);
    final errorText = AppLocalizations.of(context).settingNotSaved;
    try {
      await widget.save(value);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(errorText)));
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(widget.title),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: StreamBuilder(
          stream: _value,
          builder: (context, snapshot) => SegmentedButton<T>(
            segments: [
              for (final value in widget.values)
                ButtonSegment(value: value, label: Text(widget.label(value))),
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
