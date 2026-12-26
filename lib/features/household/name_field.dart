import 'package:material_ui/material_ui.dart';

import '../../core/names.dart';
import '../../l10n/app_localizations.dart';
import '../../network/discovery/peer.dart';

/// Suggested name of this device (B-50), the same in every language.
String defaultDeviceName(PeerPlatform platform) => platform.label;

/// Input for the name of a member or device. Checked by the surrounding
/// [Form].
class NameField extends StatelessWidget {
  const NameField({
    super.key,
    required this.controller,
    required this.label,
    this.autofocus = false,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final bool autofocus;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    autofocus: autofocus,
    textCapitalization: TextCapitalization.words,
    textInputAction: textInputAction,
    decoration: InputDecoration(labelText: label, errorMaxLines: 3),
    validator: (text) {
      final l10n = AppLocalizations.of(context);
      final name = normalizeName(text ?? '');
      if (name.isEmpty) return l10n.nameMissing;
      return isNameTooLong(name) ? l10n.nameTooLong(maxNameLength) : null;
    },
    onFieldSubmitted: (_) => onSubmitted?.call(),
  );
}
