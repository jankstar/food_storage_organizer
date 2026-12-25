import 'package:material_ui/material_ui.dart';

import '../data/db/app_database.dart';
import '../l10n/app_localizations.dart';
import 'app_theme.dart';

/// Shown instead of the app if the database cannot be opened (A-13).
class DatabaseErrorApp extends StatelessWidget {
  const DatabaseErrorApp({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appTitle,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: lightTheme,
    darkTheme: darkTheme,
    home: _DatabaseErrorPage(error),
  );
}

class _DatabaseErrorPage extends StatelessWidget {
  const _DatabaseErrorPage(this.error);

  final Object error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              spacing: 16,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: theme.colorScheme.error,
                ),
                Text(
                  l10n.databaseErrorTitle,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                Text(l10n.databaseErrorHint, textAlign: TextAlign.center),
                SelectableText(
                  switch (error) {
                    UnsupportedSchemaException(
                      :final found,
                      :final supported,
                    ) =>
                      l10n.databaseErrorVersion(found, supported),
                    // Technical description, not translated.
                    _ => '$error',
                  },
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
