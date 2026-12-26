import 'package:material_ui/material_ui.dart';

/// Shown where there are no entries yet.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.text,
    this.hint,
    this.action,
  });

  final IconData icon;
  final String text;

  /// How to begin.
  final String? hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        spacing: 16,
        children: [
          Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
          Text(
            text,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (hint case final hint?) Text(hint, textAlign: TextAlign.center),
          ?action,
        ],
      ),
    ),
  );
}
