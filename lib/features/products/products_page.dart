import 'package:material_ui/material_ui.dart';

import '../../core/widgets/empty_state.dart';
import '../../l10n/app_localizations.dart';

/// Products. Entries follow in block 2.2.
class ProductsPage extends StatelessWidget {
  const ProductsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).areaProducts)),
    body: EmptyState(
      icon: Icons.category_outlined,
      text: AppLocalizations.of(context).productsEmpty,
    ),
  );
}
