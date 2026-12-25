import 'package:material_ui/material_ui.dart';

import '../../core/widgets/empty_state.dart';
import '../../l10n/app_localizations.dart';

/// Shopping list. Entries follow in block 2.3.
class ShoppingPage extends StatelessWidget {
  const ShoppingPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).areaShopping)),
    body: EmptyState(
      icon: Icons.shopping_cart_outlined,
      text: AppLocalizations.of(context).shoppingEmpty,
    ),
  );
}
