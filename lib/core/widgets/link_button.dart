import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../l10n/app_localizations.dart';

/// Opens [url] in the browser and reports a failure.
Future<void> openLink(BuildContext context, Uri url) async {
  final messenger = ScaffoldMessenger.of(context);
  final errorText = AppLocalizations.of(context).linkNotOpened;
  var isOpen = false;
  try {
    isOpen = await AppServicesScope.servicesOf(context).openLink(url);
  } catch (_) {
    // Reported below.
  }
  if (!isOpen) messenger.showSnackBar(SnackBar(content: Text(errorText)));
}

class LinkButton extends StatelessWidget {
  const LinkButton({super.key, required this.url, required this.label});

  final Uri url;
  final String label;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => openLink(context, url),
    icon: const Icon(Icons.open_in_new),
    label: Text(label),
  );
}
