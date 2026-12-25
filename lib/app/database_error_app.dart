import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// Shown instead of the app if the database cannot be opened (A-13).
class DatabaseErrorApp extends StatelessWidget {
  const DatabaseErrorApp({super.key, required this.details});

  /// Technical description.
  final String details;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appTitle,
    theme: lightTheme,
    darkTheme: darkTheme,
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Builder(
              builder: (context) => Column(
                spacing: 16,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 48,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  Text(
                    'Die Datenbank lässt sich nicht öffnen.',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const Text(
                    'Deine Daten wurden nicht verändert oder gelöscht. '
                    'Beende die App und starte sie erneut. Hilft das nicht, '
                    'prüfe, ob eine neuere Version der App verfügbar ist.',
                    textAlign: TextAlign.center,
                  ),
                  SelectableText(
                    details,
                    style: Theme.of(context).textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
