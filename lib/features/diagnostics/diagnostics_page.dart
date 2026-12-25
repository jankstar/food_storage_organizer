import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/time_format.dart';
import '../../network/discovery/discovery_controller.dart';
import '../../network/discovery/peer.dart';
import '../../network/signaling/connect_policy.dart';
import '../../network/signaling/peer_connector.dart';
import '../../network/transport/sync_transport.dart';
import '../../network/transport/test_messages.dart';

/// Shows discovery and connections of the devices (B-70 to B-78).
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
                  if (controller.isWithoutNetwork)
                    const _NoNetworkNotice()
                  else if (controller.isNetworkUnavailable)
                    const _NetworkNotice(),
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
                  _ModeTile(
                    mode: controller.connectMode,
                    onChanged: (mode) => controller.connectMode = mode,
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
                    _PeerSection(
                      key: ValueKey(peer.deviceId),
                      controller: controller,
                      peer: peer,
                    ),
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

class _NoNetworkNotice extends StatelessWidget {
  const _NoNetworkNotice();

  @override
  Widget build(BuildContext context) => const Card(
    margin: EdgeInsets.all(16),
    child: ListTile(
      leading: Icon(Icons.wifi_off),
      title: Text('Kein WLAN. Änderungen werden später abgeglichen.'),
    ),
  );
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

/// Selects when this device connects on its own (B-76).
class _ModeTile extends StatelessWidget {
  const _ModeTile({required this.mode, required this.onChanged});

  final ConnectMode mode;
  final ValueChanged<ConnectMode> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    title: const Text('Verbindung'),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: SegmentedButton<ConnectMode>(
          segments: [
            for (final mode in ConnectMode.values)
              ButtonSegment(value: mode, label: Text(mode.label)),
          ],
          selected: {mode},
          onSelectionChanged: (selection) => onChanged(selection.single),
        ),
      ),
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
          subtitle: Text(_status(connection)),
          trailing: isConnected || controller.isConnecting(deviceId)
              ? TextButton(
                  onPressed: () => controller.disconnect(deviceId),
                  child: const Text('Trennen'),
                )
              : TextButton(
                  onPressed: _canConnect
                      ? () => controller.connect(deviceId)
                      : null,
                  child: const Text('Verbinden'),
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
  String _status(PeerState? connection) {
    if (connection is PeerConnected) {
      return 'verbunden seit ${formatTime(connection.since)}';
    }
    final ending = connection is PeerDisconnected
        ? 'getrennt: ${connection.reason.label}'
        : null;
    if (peer.status == PeerStatus.offline) {
      final offline = 'offline seit ${formatTime(peer.offlineSince!)}';
      return ending == null ? offline : '$ending, $offline';
    }
    if (!peer.isCompatible) return _updateHint;
    if (connection is PeerConnecting) return _connecting;
    return switch (_link) {
      LinkRejected(:final reason) => 'abgewiesen: ${reason.label}',
      LinkIncompatible() => _updateHint,
      LinkUnreachable() => 'nicht erreichbar',
      _ when controller.isConnecting(peer.deviceId) => _connecting,
      _ when ending != null => ending,
      LinkTrusted() => 'vertraut',
      LinkUnchecked() =>
        peer.status == PeerStatus.online ? 'online' : 'gefunden',
    };
  }

  static const _connecting = 'verbindet …';
  static const _updateHint = 'Bitte die App auf allen Geräten aktualisieren.';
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
          decoration: const InputDecoration(labelText: 'Testnachricht'),
          onSubmitted: (_) => _send(),
        ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(onPressed: _send, child: const Text('Senden')),
            TextButton(
              onPressed: widget.onSendLarge,
              child: const Text('16 KB senden'),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (record.result case final result?)
          Text('Testnachricht: ${result.label}'),
        for (final text in record.received)
          Text(
            'Empfangen: $text',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    ),
  );
}
