import 'package:material_ui/material_ui.dart';

import '../../core/widgets/empty_state.dart';

/// Products. Entries follow in block 2.2.
class ProductsPage extends StatelessWidget {
  const ProductsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Produkte')),
    body: const EmptyState(
      icon: Icons.category_outlined,
      text: 'Es gibt noch keine Produkte.',
    ),
  );
}
