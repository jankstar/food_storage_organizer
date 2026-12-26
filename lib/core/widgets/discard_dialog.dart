import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Asks whether changed input may be lost (B-33).
Future<bool> confirmDiscard(BuildContext context) async {
  final isConfirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return AlertDialog(
        title: Text(l10n.discardTitle),
        content: Text(l10n.discardText),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.discardCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.discard),
          ),
        ],
      );
    },
  );
  return isConfirmed ?? false;
}
