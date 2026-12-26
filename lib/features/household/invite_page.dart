import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/names.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../../data/repositories/household.dart';
import '../../l10n/app_localizations.dart';
import '../../network/pairing/pairing_inviter.dart';
import '../../network/pairing/pairing_messages.dart';
import 'name_field.dart';
import 'qr_view.dart';

/// Shows an invitation and asks whether to admit the device that uses it
/// (B-52, S-04). The invitation ends when the page is left (S-02).
class InvitePage extends StatefulWidget {
  const InvitePage({super.key, required this.inviter, required this.overview});

  final PairingInviter inviter;

  /// Members as of now.
  final HouseholdOverview overview;

  @override
  State<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends State<InvitePage> {
  /// Updates the remaining time.
  Timer? _ticker;
  bool _isStarting = true;

  @override
  void initState() {
    super.initState();
    widget.inviter.addListener(_onInviter);
    if (widget.inviter.canAdmit) {
      scheduleMicrotask(() => unawaited(_invite()));
      _ticker = Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another area counts as leaving the page, too.
    if (!Visibility.of(context)) _end();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    widget.inviter.removeListener(_onInviter);
    _end();
    super.dispose();
  }

  /// Not while the widgets are being built or removed.
  void _end() {
    final inviter = widget.inviter;
    scheduleMicrotask(() => unawaited(inviter.end()));
  }

  void _onInviter() => setState(() {});

  Future<void> _invite() async {
    await widget.inviter.invite();
    // Left in the meantime.
    if (!mounted) return widget.inviter.end();
    setState(() => _isStarting = false);
  }

  Future<void> _copy(String text) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = AppLocalizations.of(context).inviteCopied;
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _accept(PairRequest request, DeviceOwner owner) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.inviter.accept(owner);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.deviceNotAdmitted)));
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.deviceAdmitted(request.name))),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inviter = widget.inviter;
    return PageShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.deviceAdmit)),
        body: SafeArea(
          child: switch ((inviter.request, inviter.invitation)) {
            _ when !inviter.canAdmit => EmptyState(
              icon: Icons.info_outline,
              text: l10n.inviteImpossible,
            ),
            (final request?, _) => _RequestView(
              key: ValueKey(request.deviceId),
              request: request,
              overview: widget.overview,
              onAccept: (owner) => _accept(request, owner),
              onDecline: inviter.decline,
            ),
            (null, final invitation?) => _invitation(l10n, invitation.encode()),
            _ when _isStarting => const SizedBox(),
            _ => EmptyState(
              icon: Icons.timer_off_outlined,
              text: inviter.isLocked ? l10n.inviteLocked : l10n.inviteExpired,
              action: FilledButton(
                onPressed: _invite,
                child: Text(l10n.inviteNew),
              ),
            ),
          },
        ),
      ),
    );
  }

  Widget _invitation(AppLocalizations l10n, String text) {
    // Rounded up, so that it begins with 5:00 and never shows 0:00.
    final seconds = (widget.inviter.remaining.inMilliseconds / 1000).ceil();
    final rest = '${seconds % 60}'.padLeft(2, '0');
    final time = '${seconds ~/ 60}:$rest';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(l10n.inviteHint),
        const SizedBox(height: 16),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: QrView(data: text, label: l10n.inviteCode),
          ),
        ),
        const SizedBox(height: 16),
        Text(l10n.inviteRemaining(time), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () => _copy(text),
          icon: const Icon(Icons.copy),
          label: Text(l10n.inviteCopy),
        ),
      ],
    );
  }
}

/// Name and platform of the device, and the choice of its owner.
class _RequestView extends StatefulWidget {
  const _RequestView({
    super.key,
    required this.request,
    required this.overview,
    required this.onAccept,
    required this.onDecline,
  });

  final PairRequest request;
  final HouseholdOverview overview;
  final Future<void> Function(DeviceOwner owner) onAccept;
  final VoidCallback onDecline;

  @override
  State<_RequestView> createState() => _RequestViewState();
}

class _RequestViewState extends State<_RequestView> {
  /// Stands for the choice of a new member. Ids are never empty.
  static const _newMember = '';

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();

  /// Nothing is chosen in advance, so that nobody confirms a wrong owner.
  String? _owner;
  bool _isBusy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    if (_owner == _newMember && !_form.currentState!.validate()) return;
    setState(() => _isBusy = true);
    await widget.onAccept(
      _owner == _newMember
          ? NewMember(normalizeName(_name.text))
          : ExistingMember(_owner!),
    );
    if (mounted) setState(() => _isBusy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final own = widget.overview.ownMember;
    final request = widget.request;
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          Semantics(
            liveRegion: true,
            child: ListTile(
              title: Text(l10n.admitQuestion(request.name)),
              subtitle: Text(request.platform.label),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(
              l10n.admitOwner,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          RadioGroup<String>(
            groupValue: _owner,
            onChanged: (value) => setState(() => _owner = value),
            child: Column(
              children: [
                if (own != null)
                  RadioListTile(
                    value: own.id,
                    title: Text(l10n.admitOwn),
                    subtitle: Text(own.name),
                  ),
                for (final member in widget.overview.members)
                  if (member.id != own?.id)
                    RadioListTile(value: member.id, title: Text(member.name)),
                RadioListTile(
                  value: _newMember,
                  title: Text(l10n.admitNewMember),
                ),
              ],
            ),
          ),
          if (_owner == _newMember)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: NameField(
                controller: _name,
                label: l10n.memberName,
                autofocus: true,
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 8,
              overflowSpacing: 8,
              children: [
                TextButton(
                  onPressed: _isBusy ? null : widget.onDecline,
                  child: Text(l10n.admitDecline),
                ),
                FilledButton(
                  onPressed: _isBusy || _owner == null ? null : _accept,
                  child: Text(l10n.admit),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
