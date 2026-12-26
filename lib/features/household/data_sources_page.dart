import 'package:material_ui/material_ui.dart';

import '../../core/widgets/link_button.dart';
import '../../data/ean/links.dart';
import '../../l10n/app_localizations.dart';

/// Where data from the internet comes from, with its licenses (B-43).
class DataSourcesPage extends StatelessWidget {
  const DataSourcesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.dataSources)),
      body: ListView(
        children: [
          for (final (title, subtitle, url) in [
            (l10n.openFoodFacts, l10n.openFoodFactsText, Links.openFoodFacts),
            (
              l10n.licenseDatabase,
              l10n.licenseDatabaseText,
              Links.databaseLicense,
            ),
            (
              l10n.licenseContents,
              l10n.licenseContentsText,
              Links.contentsLicense,
            ),
            (l10n.licenseImages, l10n.licenseImagesText, Links.imagesLicense),
          ])
            ListTile(
              title: Text(title),
              subtitle: Text(subtitle),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => openLink(context, url),
            ),
        ],
      ),
    );
  }
}
