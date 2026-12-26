import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/household_controller.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../../data/repositories/household.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../../network/pairing/invitation.dart';
import '../../network/pairing/pairing_joiner.dart';
import '../scanner/scanner_page.dart';
import 'name_field.dart';

/// Joins a household with an invitation from the camera or as text (B-57).
class JoinHouseholdPage extends StatefulWidget {
  const JoinHouseholdPage({super.key, required this.household});

  final HouseholdController household;

  @override
  State<JoinHouseholdPage> createState() => _JoinHouseholdPageState();
}

class _JoinHouseholdPageState extends State<JoinHouseholdPage> {
  final _form = GlobalKey<FormState>();
  final _invitation = TextEditingController();
  late final _deviceName = TextEditingController(
    text: defaultDeviceName(widget.household.platform),
  );
  bool _isBusy = false;
  JoinFailure? _failure;

  @override
  void initState() {
    super.initState();
    widget.household.addListener(_onHousehold);
  }

  @override
  void dispose() {
    final household = widget.household..removeListener(_onHousehold);
    // Not while the widgets are being removed, since others listen, too.
    scheduleMicrotask(() => unawaited(household.cancelJoin()));
    _invitation.dispose();
    _deviceName.dispose();
    super.dispose();
  }

  void _onHousehold() {
    if (widget.household.discovery != null) {
      widget.household.removeListener(_onHousehold);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).joined)),
      );
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      if (widget.household.joinState case JoinFailed(:final failure)) {
        _failure = failure;
      }
    });
  }

  Future<void> _scan() async {
    final text = await Navigator.of(context).push(
      MaterialPageRoute<String>(builder: (_) => const ScannerPage.invitation()),
    );
    if (text == null || !mounted) return;
    _invitation.text = text;
    await _join();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    setState(() {
      _invitation.text = text.trim();
      _failure = null;
    });
  }

  Future<void> _join() async {
    if (_isBusy) return;
    setState(() => _failure = null);
    final invitation = Invitation.tryParse(_invitation.text);
    if (invitation == null) {
      return setState(() => _failure = JoinFailure.invalid);
    }
    if (!_form.currentState!.validate()) return;
    setState(() => _isBusy = true);
    try {
      final data = await widget.household.repository.ownData();
      if (!mounted) return;
      var startEmpty = false;
      if (data.products > 0 || data.entries > 0) {
        final choice = await _askAboutData(data);
        if (choice == null || !mounted) return;
        startEmpty = choice;
      }
      await widget.household.join(
        invitation,
        deviceName: _deviceName.text,
        startEmpty: startEmpty,
      );
    } catch (_) {
      if (mounted) setState(() => _failure = JoinFailure.notSaved);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  /// Whether to start empty. Null if the user wants neither (S-08).
  Future<bool?> _askAboutData(OwnData data) => showDialog<bool>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      return AlertDialog(
        scrollable: true,
        title: Text(l10n.joinDataTitle),
        content: Text(
          l10n.joinDataText(
            l10n.joinDataProducts(data.products),
            l10n.joinDataEntries(data.entries),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.joinEmpty),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.joinKeep),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PageShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.householdJoin)),
        body: SafeArea(
          child: switch (widget.household.joinState) {
            JoinSearching() => _progress(
              l10n,
              l10n.joinSearching,
              hint: l10n.joinSearchingHint,
            ),
            JoinAsking() => _progress(l10n, l10n.joinAsking),
            JoinFailed() || null => _input(l10n),
          },
        ),
      ),
    );
  }

  Widget _progress(AppLocalizations l10n, String text, {String? hint}) =>
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            spacing: 24,
            children: [
              const CircularProgressIndicator(),
              Semantics(
                liveRegion: true,
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              if (hint != null) Text(hint, textAlign: TextAlign.center),
              OutlinedButton(
                onPressed: widget.household.cancelJoin,
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ),
      );

  Widget _input(AppLocalizations l10n) => Form(
    key: _form,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_failure case final failure?)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Semantics(
              liveRegion: true,
              child: Text(
                failure.label(l10n),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        NameField(controller: _deviceName, label: l10n.deviceName),
        const SizedBox(height: 24),
        Text(l10n.invitationHint),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _isBusy ? null : _scan,
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(l10n.invitationScan),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _invitation,
          minLines: 2,
          maxLines: 5,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: l10n.invitation,
            suffixIcon: IconButton(
              onPressed: _paste,
              tooltip: l10n.invitationPaste,
              icon: const Icon(Icons.content_paste),
            ),
          ),
          onChanged: (_) => setState(() => _failure = null),
        ),
        const SizedBox(height: 24),
        FilledButton(onPressed: _isBusy ? null : _join, child: Text(l10n.join)),
      ],
    ),
  );
}
