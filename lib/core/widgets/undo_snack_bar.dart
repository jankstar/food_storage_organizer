import 'package:material_ui/material_ui.dart';

/// Replaces other messages by one that offers to take the last action back
/// (B-04).
void showUndoSnackBar(
  ScaffoldMessengerState messenger, {
  required String text,
  required String undoLabel,
  required VoidCallback onUndo,
}) => messenger
  ..clearSnackBars()
  ..showSnackBar(
    SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 8),
      persist: false,
      action: SnackBarAction(label: undoLabel, onPressed: onUndo),
    ),
  );
