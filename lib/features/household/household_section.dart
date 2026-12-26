import 'package:material_ui/material_ui.dart';

import '../../app/household_controller.dart';
import '../../data/repositories/household.dart';
import '../../l10n/app_localizations.dart';
import '../../network/discovery/peer.dart';
import 'create_household_page.dart';
import 'invite_page.dart';
import 'join_household_page.dart';
import 'member_avatar.dart';

/// Members with their devices, or how to get into a household (B-50, B-51).
class HouseholdSection extends StatefulWidget {
  const HouseholdSection({super.key, required this.household});

  final HouseholdController household;

  @override
  State<HouseholdSection> createState() => _HouseholdSectionState();
}

class _HouseholdSectionState extends State<HouseholdSection> {
  late final Stream<HouseholdOverview> _overview = widget.household.repository
      .watch();

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.household,
      builder: (context, _) => StreamBuilder(
        stream: _overview,
        builder: (context, snapshot) {
          final overview = snapshot.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.household.hasKey) _keyNotice(l10n),
              if (snapshot.hasError)
                ListTile(
                  leading: const Icon(Icons.error_outline),
                  title: Text(l10n.householdNotLoaded),
                )
              else if (overview != null)
                ...overview.hasHousehold
                    ? _household(l10n, overview)
                    : _noHousehold(l10n, overview),
              const Divider(),
            ],
          );
        },
      ),
    );
  }

  Widget _keyNotice(AppLocalizations l10n) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.all(16),
      color: colors.errorContainer,
      child: ListTile(
        textColor: colors.onErrorContainer,
        iconColor: colors.onErrorContainer,
        leading: const Icon(Icons.key_off),
        title: Text(l10n.keyUnavailable),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.keyUnavailableHint),
            TextButton(
              onPressed: widget.household.retryKey,
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _noHousehold(AppLocalizations l10n, HouseholdOverview overview) {
    final hasKey = widget.household.hasKey;
    return [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          overview.needsReadmission
              ? l10n.householdReadmission
              : l10n.householdNone,
        ),
      ),
      ListTile(
        enabled: hasKey,
        leading: const Icon(Icons.add_home_outlined),
        title: Text(l10n.householdCreate),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(CreateHouseholdPage(household: widget.household)),
      ),
      ListTile(
        enabled: hasKey,
        leading: const Icon(Icons.group_add_outlined),
        title: Text(l10n.householdJoin),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(JoinHouseholdPage(household: widget.household)),
      ),
    ];
  }

  List<Widget> _household(AppLocalizations l10n, HouseholdOverview overview) {
    final inviter = widget.household.inviter;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Semantics(
          header: true,
          child: Text(
            l10n.members,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      for (final member in overview.members) ...[
        ListTile(
          leading: MemberAvatar(name: member.name, color: member.color),
          title: Text(member.name),
        ),
        for (final device in member.devices) _device(l10n, device),
      ],
      if (overview.unassigned.isNotEmpty) ...[
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.question_mark)),
          title: Text(l10n.withoutMember),
        ),
        for (final device in overview.unassigned) _device(l10n, device),
      ],
      ListTile(
        enabled: inviter != null,
        leading: const Icon(Icons.qr_code),
        title: Text(l10n.deviceAdmit),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(InvitePage(inviter: inviter!, overview: overview)),
      ),
    ];
  }

  Widget _device(AppLocalizations l10n, HouseholdDevice device) => ListTile(
    contentPadding: const EdgeInsetsDirectional.only(start: 40, end: 16),
    leading: Icon(switch (device.platform) {
      PeerPlatform.ios => Icons.phone_iphone,
      PeerPlatform.macos => Icons.laptop_mac,
      null => Icons.devices_other,
    }),
    title: Text(device.name ?? l10n.unknownDevice),
    subtitle: device.isOwn ? Text(l10n.ownDevice) : null,
  );
}
