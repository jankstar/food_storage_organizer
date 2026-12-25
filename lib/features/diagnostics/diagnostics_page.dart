import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/time_format.dart';
import '../../network/discovery/discovery_controller.dart';
import '../../network/discovery/peer.dart';
import '../../network/signaling/peer_connector.dart';

/// Shows the state of the device discovery (B-70, B-72, B-73).
class DiagnosticsPage extends StatelessWidget {
  const DiagnosticsPage({super.key, required this.controller});

  final DiscoveryController controller;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Diagnose')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final peers = controller.peers;
          final entries = controller.logEntries;
          final hasOffline = peers.any((p) => p.status == PeerStatus.offline);
          return CustomScrollView(
            slivers: [
              SliverList.list(
                children: [
                  if (controller.isNetworkUnavailable) const _NetworkNotice(),
                  if (controller.hasUnreachablePeer)
                    _UnreachableNotice(onRetry: controller.retryUnreachable),
                  const _SectionHeader('Dieses Gerät'),
                  ListTile(
                    title: const Text('Geräte-ID'),
                    subtitle: SelectableText(controller.own.deviceId),
                  ),
                  ListTile(
                    title: const Text('Port'),
                    subtitle: Text(controller.port?.toString() ?? '–'),
                  ),
                  ListTile(
                    title: const Text('Suche'),
                    subtitle: Text(switch (controller.searchState) {
                      SearchState.stopped => 'beendet',
                      SearchState.starting => 'startet',
                      SearchState.running => 'läuft',
                      SearchState.failed => 'fehlgeschlagen',
                    }),
                  ),
                  _SectionHeader(
                    'Geräte',
                    action: TextButton(
                      onPressed: hasOffline
                          ? controller.removeOfflinePeers
                          : null,
                      child: const Text('Offline entfernen'),
                    ),
                  ),
                  if (peers.isEmpty)
                    const ListTile(title: Text('Keine Geräte gefunden')),
                  for (final peer in peers)
                    _PeerTile(peer, controller.linkOf(peer.deviceId)),
                  _SectionHeader(
                    'Ereignisse',
                    action: TextButton(
                      onPressed: entries.isEmpty
                          ? null
                          : () => _copyLog(context),
                      child: const Text('Kopieren'),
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
      ),
    ),
  );

  Future<void> _copyLog(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: controller.logText));
    messenger.showSnackBar(
      const SnackBar(content: Text('Ereignisprotokoll kopiert')),
    );
  }
}

class _NetworkNotice extends StatelessWidget {
  const _NetworkNotice();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.all(16),
      color: colors.errorContainer,
      child: ListTile(
        textColor: colors.onErrorContainer,
        iconColor: colors.onErrorContainer,
        leading: const Icon(Icons.wifi_off),
        title: const Text(
          'Ohne Zugriff auf das lokale Netzwerk kann nicht abgeglichen werden.',
        ),
        subtitle: const Text(
          'Zugriff erlauben: Einstellungen > Datenschutz & Sicherheit > '
          'Lokales Netzwerk.\n'
          'Möglicherweise fehlt auch die WLAN-Verbindung.',
        ),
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
      title: const Text(
        'Gerät gefunden, aber nicht erreichbar. Möglicherweise trennt der '
        'Router die Geräte voneinander.',
      ),
      subtitle: Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          onPressed: onRetry,
          child: const Text('Erneut versuchen'),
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

class _PeerTile extends StatelessWidget {
  const _PeerTile(this.peer, this.link);

  final Peer peer;
  final LinkState link;

  @override
  Widget build(BuildContext context) => ListTile(
    enabled: peer.status != PeerStatus.offline,
    leading: Icon(switch (peer.platform) {
      PeerPlatform.ios => Icons.phone_iphone,
      PeerPlatform.macos => Icons.laptop_mac,
    }),
    title: Text(peer.label),
    subtitle: Text(_status),
  );

  /// Status text (B-74).
  String get _status {
    if (peer.status == PeerStatus.offline) {
      return 'offline seit ${formatTime(peer.offlineSince!)}';
    }
    if (!peer.isCompatible) return _updateHint;
    return switch (link) {
      LinkTrusted() => 'vertraut',
      LinkRejected(:final reason) => 'abgewiesen: ${reason.label}',
      LinkIncompatible() => _updateHint,
      LinkUnreachable() => 'nicht erreichbar',
      LinkUnchecked() =>
        peer.status == PeerStatus.online ? 'online' : 'gefunden',
    };
  }

  static const _updateHint = 'Bitte die App auf allen Geräten aktualisieren.';
}
