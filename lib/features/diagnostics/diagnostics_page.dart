import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/household_controller.dart';
import '../../data/repositories/settings_repository.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../../network/discovery/discovery_controller.dart';
import '../../network/discovery/peer.dart';
import '../../network/signaling/peer_connector.dart';
import '../../network/transport/sync_transport.dart';
import '../../network/transport/test_messages.dart';
import '../household/connect_mode_tile.dart';

/// Shows discovery and connections of the devices (B-70 to B-78).
class DiagnosticsPage extends StatelessWidget {
  const DiagnosticsPage({
    super.key,
    required this.household,
    required this.settings,
  });

  final HouseholdController household;
  final SettingsRepository settings;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).diagnostics)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: household,
        builder: (context, _) => switch (household.discovery) {
          final controller? => _DiscoveryView(
            controller: controller,
            settings: settings,
          ),
          null => _view(context),
        },
      ),
    ),
  );

  /// Without a household, there is neither search nor port (S-49).
  Widget _view(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      children: [
        _SectionHeader(l10n.ownDevice),
        ListTile(
          title: Text(l10n.deviceId),
          subtitle: SelectableText(household.deviceId),
        ),
        ConnectModeTile(settings: settings),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(
            household.hasKey
                ? l10n.searchWithoutHousehold
                : l10n.keyUnavailable,
          ),
        ),
      ],
    );
  }
}

class _DiscoveryView extends StatelessWidget {
  const _DiscoveryView({required this.controller, required this.settings});

  final DiscoveryController controller;
  final SettingsRepository settings;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final peers = controller.peers;
      final entries = controller.logEntries;
      final hasOffline = peers.any((p) => p.status == PeerStatus.offline);
      return CustomScrollView(
        slivers: [
          SliverList.list(
            children: [
              if (controller.isWithoutNetwork)
                const _NoNetworkNotice()
              else if (controller.isNetworkUnavailable)
                const _NetworkNotice(),
              if (controller.hasUnreachablePeer)
                _UnreachableNotice(onRetry: controller.retryUnreachable),
              _SectionHeader(l10n.ownDevice),
              ListTile(
                title: Text(l10n.deviceId),
                subtitle: SelectableText(controller.own.deviceId),
              ),
              ListTile(
                title: Text(l10n.port),
                subtitle: Text(controller.port?.toString() ?? '–'),
              ),
              ListTile(
                title: Text(l10n.search),
                subtitle: Text(controller.searchState.label(l10n)),
              ),
              ConnectModeTile(settings: settings),
              _SectionHeader(
                l10n.devices,
                action: TextButton(
                  onPressed: hasOffline ? controller.removeOfflinePeers : null,
                  child: Text(l10n.removeOffline),
                ),
              ),
              if (peers.isEmpty) ListTile(title: Text(l10n.noDevices)),
              for (final peer in peers)
                _PeerSection(
                  key: ValueKey(peer.deviceId),
                  controller: controller,
                  peer: peer,
                ),
              _SectionHeader(
                l10n.events,
                action: TextButton(
                  onPressed: entries.isEmpty ? null : () => _copyLog(context),
                  child: Text(l10n.copy),
                ),
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            // Newest entry first.
            sliver: SliverList.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) => Text(
                entries[entries.length - 1 - index].toString(),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        ],
      );
    },
  );

  Future<void> _copyLog(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = AppLocalizations.of(context).eventLogCopied;
    await Clipboard.setData(ClipboardData(text: controller.logText));
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }
}

class _NoNetworkNotice extends StatelessWidget {
  const _NoNetworkNotice();

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.all(16),
    child: ListTile(
      leading: const Icon(Icons.wifi_off),
      title: Text(AppLocalizations.of(context).noNetwork),
    ),
  );
}

class _NetworkNotice extends StatelessWidget {
  const _NetworkNotice();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.all(16),
      color: colors.errorContainer,
      child: ListTile(
        textColor: colors.onErrorContainer,
        iconColor: colors.onErrorContainer,
        leading: const Icon(Icons.wifi_off),
        title: Text(l10n.networkDenied),
        subtitle: Text(l10n.networkDeniedHint),
      ),
    );
  }
}

class _UnreachableNotice extends StatelessWidget {
  const _UnreachableNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.all(16),
    child: ListTile(
      leading: const Icon(Icons.portable_wifi_off),
      title: Text(AppLocalizations.of(context).deviceUnreachable),
      subtitle: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          onPressed: onRetry,
          child: Text(AppLocalizations.of(context).retry),
        ),
      ),
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        ?action,
      ],
    ),
  );
}

/// A device with its state, and test messages while it is connected.
class _PeerSection extends StatelessWidget {
  const _PeerSection({super.key, required this.controller, required this.peer});

  final DiscoveryController controller;
  final Peer peer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final deviceId = peer.deviceId;
    final connection = controller.connectionOf(deviceId);
    final isConnected = connection is PeerConnected;
    final record = controller.testRecordOf(deviceId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          enabled: isConnected || peer.status != PeerStatus.offline,
          leading: Icon(switch (peer.platform) {
            PeerPlatform.ios => Icons.phone_iphone,
            PeerPlatform.macos => Icons.laptop_mac,
          }),
          title: Text(peer.label),
          subtitle: Text(_status(context, connection)),
          trailing: isConnected || controller.isConnecting(deviceId)
              ? TextButton(
                  onPressed: () => controller.disconnect(deviceId),
                  child: Text(l10n.disconnect),
                )
              : TextButton(
                  onPressed: _canConnect
                      ? () => controller.connect(deviceId)
                      : null,
                  child: Text(l10n.connect),
                ),
        ),
        if (isConnected)
          _TestInput(
            onSend: (text) => controller.sendTestText(deviceId, text),
            onSendLarge: () => controller.sendLargeTest(deviceId),
          ),
        if (record != null) _TestLog(record),
      ],
    );
  }

  LinkState get _link => controller.linkOf(peer.deviceId);

  bool get _canConnect =>
      peer.status == PeerStatus.online &&
      peer.isCompatible &&
      switch (_link) {
        LinkRejected() || LinkIncompatible() => false,
        LinkUnchecked() || LinkTrusted() || LinkUnreachable() => true,
      };

  /// Status text (B-74, B-75).
  String _status(BuildContext context, PeerState? connection) {
    final l10n = AppLocalizations.of(context);
    if (connection is PeerConnected) {
      return l10n.statusConnectedSince(formatTime(context, connection.since));
    }
    final ending = connection is PeerDisconnected
        ? l10n.statusDisconnected(connection.reason.label(l10n))
        : null;
    if (peer.status == PeerStatus.offline) {
      final offline = l10n.statusOfflineSince(
        formatTime(context, peer.offlineSince!),
      );
      return ending == null ? offline : '$ending, $offline';
    }
    if (!peer.isCompatible) return l10n.updateRequired;
    if (connection is PeerConnecting) return l10n.statusConnecting;
    return switch (_link) {
      LinkRejected(:final reason) => l10n.statusRejected(reason.label(l10n)),
      LinkIncompatible() => l10n.updateRequired,
      LinkUnreachable() => l10n.statusUnreachable,
      _ when controller.isConnecting(peer.deviceId) => l10n.statusConnecting,
      _ when ending != null => ending,
      LinkTrusted() => l10n.statusTrusted,
      LinkUnchecked() =>
        peer.status == PeerStatus.online ? l10n.statusOnline : l10n.statusFound,
    };
  }
}

/// Sends test messages (B-78).
class _TestInput extends StatefulWidget {
  const _TestInput({required this.onSend, required this.onSendLarge});

  final ValueChanged<String> onSend;
  final VoidCallback onSendLarge;

  @override
  State<_TestInput> createState() => _TestInputState();
}

class _TestInputState extends State<_TestInput> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    if (_text.text.isEmpty) return;
    widget.onSend(_text.text);
    _text.clear();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _text,
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context).testMessage,
          ),
          onSubmitted: (_) => _send(),
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: _send,
              child: Text(AppLocalizations.of(context).testSend),
            ),
            TextButton(
              onPressed: widget.onSendLarge,
              child: Text(AppLocalizations.of(context).testSendLarge),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Result of the last test message and the received texts.
class _TestLog extends StatelessWidget {
  const _TestLog(this.record);

  final TestRecord record;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (record.result case final result?)
            Text(l10n.testMessageResult(result.label(l10n))),
          for (final text in record.received)
            Text(
              l10n.testMessageReceived(text),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}
