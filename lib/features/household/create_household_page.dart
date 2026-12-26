import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/household_controller.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../../l10n/app_localizations.dart';
import 'name_field.dart';

/// Creates a household with this device as the first one (B-50).
class CreateHouseholdPage extends StatefulWidget {
  const CreateHouseholdPage({super.key, required this.household});

  final HouseholdController household;

  @override
  State<CreateHouseholdPage> createState() => _CreateHouseholdPageState();
}

class _CreateHouseholdPageState extends State<CreateHouseholdPage> {
  final _form = GlobalKey<FormState>();
  final _memberName = TextEditingController();
  late final _deviceName = TextEditingController(
    text: defaultDeviceName(widget.household.platform),
  );
  bool _isBusy = false;
  bool _hasFailed = false;

  @override
  void dispose() {
    _memberName.dispose();
    _deviceName.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_isBusy || !_form.currentState!.validate()) return;
    setState(() {
      _isBusy = true;
      _hasFailed = false;
    });
    try {
      await widget.household.create(
        memberName: _memberName.text,
        deviceName: _deviceName.text,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _hasFailed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PageShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.householdCreate)),
        body: SafeArea(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(l10n.householdCreateHint),
                const SizedBox(height: 16),
                NameField(
                  controller: _memberName,
                  label: l10n.ownName,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),
                NameField(
                  controller: _deviceName,
                  label: l10n.deviceName,
                  onSubmitted: _create,
                ),
                const SizedBox(height: 24),
                if (_hasFailed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.householdNotSaved,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                FilledButton(
                  onPressed: _isBusy ? null : _create,
                  child: Text(l10n.householdCreate),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
