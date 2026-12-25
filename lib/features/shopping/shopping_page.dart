import 'package:material_ui/material_ui.dart';

import '../../core/widgets/empty_state.dart';

/// Shopping list. Entries follow in block 2.3.
class ShoppingPage extends StatelessWidget {
  const ShoppingPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Einkauf')),
    body: const EmptyState(
      icon: Icons.shopping_cart_outlined,
      text: 'Die Einkaufsliste ist leer.',
    ),
  );
}
