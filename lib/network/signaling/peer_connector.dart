import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../discovery/peer.dart';
import 'connection.dart';
import 'handshake.dart';
import 'handshake_result.dart';
import 'verification.dart';

/// Result of the connections to a visible peer (B-74).
sealed class LinkState {
  const LinkState();
}

class LinkUnchecked extends LinkState {
  const LinkUnchecked();
}

class LinkTrusted extends LinkState {
  const LinkTrusted();
}

class LinkRejected extends LinkState {
  const LinkRejected(this.reason);

  final RejectReason reason;
}

class LinkIncompatible extends LinkState {
  const LinkIncompatible();
}

/// Failed three times in a row. Attempts go on.
class LinkUnreachable extends LinkState {
  const LinkUnreachable();
}

/// Connection state of one appearance of a peer. A peer that disappears and
/// comes back gets a new object, so late results of the old one are dropped.
class _Link {
  _Link(this.peer);

  Peer peer;
  LinkState state = const LinkUnchecked();
  bool isRequested = false;
  bool isDialing = false;

  /// Failures in a row.
  int failures = 0;

  /// Exponent of the next waiting time.
  int backoff = 0;
  Timer? timer;

  /// Stops the outgoing connection of the moment.
  void Function()? cancelDial;

  /// Trusted, rejected and incompatible peers are not contacted again.
  bool get isSettled => switch (state) {
    LinkTrusted() || LinkRejected() || LinkIncompatible() => true,
    LinkUnchecked() || LinkUnreachable() => false,
  };

  void dispose() {
    timer?.cancel();
    timer = null;
    cancelDial?.call();
    cancelDial = null;
  }
}

/// Builds connections to visible peers and accepts theirs (S-24 to S-35).
///
/// It does not decide when to connect: someone else calls [request].
class PeerConnector {
  PeerConnector({
    required this.ownDeviceId,
    required this._dial,
    required this._verify,
    required this._resolveAgain,
    required this._log,
    required this._onChanged,
  });

  /// Time per address (S-26).
  static const dialTimeout = Duration(seconds: 3);

  /// Time the device with the smaller id has to connect (S-24).
  static const waitForPeer = Duration(seconds: 15);
  static const maxRetryDelay = Duration(seconds: 30);
  static const failuresUntilUnreachable = 3;

  /// Incoming connections that may be unverified at once (S-35).
  static const maxUnverified = 8;

  final String ownDeviceId;
  final Dial _dial;
  final Verify _verify;
  final void Function(String deviceId) _resolveAgain;
  final void Function(String message) _log;
  final void Function() _onChanged;

  final Map<String, _Link> _links = {};
  final Set<Verification> _incoming = {};
  bool _isActive = false;

  LinkState stateOf(String deviceId) =>
      _links[deviceId]?.state ?? const LinkUnchecked();

  bool get hasUnreachable =>
      _links.values.any((link) => link.state is LinkUnreachable);

  void start() => _isActive = true;

  /// Ends all connections, waiting times and retries (S-34).
  void stop() {
    _isActive = false;
    final links = _links.values.toList();
    final incoming = _incoming.toList();
    _links.clear();
    _incoming.clear();
    for (final link in links) {
      link.dispose();
    }
    for (final verification in incoming) {
      verification.cancel();
    }
  }

  /// Adds a visible peer or updates its addresses.
  void peerVisible(Peer peer) {
    if (!_isActive) return;
    (_links[peer.deviceId] ??= _Link(peer)).peer = peer;
  }

  /// Forgets a peer that is no longer visible, including its result.
  void peerGone(String deviceId) => _links.remove(deviceId)?.dispose();

  /// Asks for a checked connection to a visible peer.
  void request(String deviceId) {
    final link = _links[deviceId];
    if (link == null || link.isRequested || link.isSettled) return;
    link.isRequested = true;
    if (ownDeviceId.compareTo(deviceId) < 0) {
      unawaited(_connect(link));
    } else {
      link.timer = Timer(waitForPeer, () {
        _log(
          '${link.peer.label}: keine Verbindung nach '
          '${waitForPeer.inSeconds} s, eigener Versuch',
        );
        unawaited(_connect(link));
      });
    }
  }

  /// Tries all unreachable peers again without waiting.
  void retryUnreachable() {
    for (final link in _links.values.toList()) {
      if (link.state is! LinkUnreachable || link.isDialing) continue;
      link.timer?.cancel();
      link.backoff = 0;
      unawaited(_connect(link));
    }
  }

  /// Checks an incoming connection (S-35).
  void accept(ByteConnection connection) {
    if (!_isActive) {
      connection.abort();
      return;
    }
    if (_incoming.length >= maxUnverified) {
      connection.abort();
      _log(
        'Eingehend von ${connection.remoteAddress}: geschlossen, zu viele '
        'ungeprüfte Verbindungen',
      );
      return;
    }
    _Link? link;
    final verification = _verify(connection, (deviceId) {
      link = _links[deviceId];
      return switch (link?.state) {
        null => DeviceCheck.unknown,
        LinkRejected() => DeviceCheck.alreadyRejected,
        _ => DeviceCheck.accepted,
      };
    });
    _incoming.add(verification);
    unawaited(
      verification.result.then((result) {
        // Stopped in the meantime.
        if (!_incoming.remove(verification)) return;
        final current = link;
        final from = 'von ${connection.remoteAddress}';
        if (current == null) {
          _log('Eingehend $from: ${_describe(result)}');
        } else if (_isCurrent(current)) {
          _apply(current, result, from);
        }
      }),
    );
  }

  bool _isCurrent(_Link link) => identical(_links[link.peer.deviceId], link);

  /// One round over all addresses of the peer.
  Future<void> _connect(_Link link) async {
    link.timer = null;
    if (link.isDialing || link.isSettled || !_isCurrent(link)) return;
    link.isDialing = true;
    final result = await _dialAndVerify(link);
    if (!_isCurrent(link)) return;
    link.isDialing = false;
    link.cancelDial = null;
    if (link.isSettled || result is! Unfinished) return;
    _scheduleRetry(link);
  }

  /// Returns null if an incoming connection settled the matter first.
  Future<HandshakeResult?> _dialAndVerify(_Link link) async {
    final port = link.peer.port;
    final addresses = dialOrder(link.peer.addresses);
    if (port == null || addresses.isEmpty) {
      _log('${link.peer.label}: keine erreichbare Adresse bekannt');
      return const Unfinished('keine Adresse');
    }
    for (final address in addresses) {
      final connection = await _dialOne(link, address, port);
      if (!_isCurrent(link)) {
        connection?.abort();
        return null;
      }
      if (link.isSettled) {
        connection?.abort();
        return null;
      }
      if (connection == null) continue;

      final verification = _verify(
        connection,
        (deviceId) => deviceId == link.peer.deviceId
            ? DeviceCheck.accepted
            : DeviceCheck.mismatch,
      );
      link.cancelDial = verification.cancel;
      final result = await verification.result;
      if (_isCurrent(link)) _apply(link, result, 'zu $address');
      return result;
    }
    return const Unfinished('nicht erreichbar');
  }

  Future<ByteConnection?> _dialOne(_Link link, String address, int port) async {
    final pending = _dial(address, port);
    link.cancelDial = pending.cancel;
    try {
      return await pending.connection.timeout(dialTimeout);
    } catch (error) {
      pending.cancel();
      if (_isCurrent(link)) {
        _log(
          '${link.peer.label} zu $address: '
          '${_describeDialError(error)}',
        );
      }
      return null;
    }
  }

  void _apply(_Link link, HandshakeResult result, String route) {
    final text = '${link.peer.label} $route: ${_describe(result)}';
    // Two connections may run at the same time. A proven identity outweighs
    // whatever happens on the other one.
    if (link.state is LinkTrusted && result is! Trusted) {
      _log('$text (bleibt vertraut)');
      return;
    }
    _log(text);
    switch (result) {
      case Trusted():
        link.failures = 0;
        link.backoff = 0;
        _settle(link, const LinkTrusted());
      case Rejected(:final reason):
        _settle(link, LinkRejected(reason));
      case IncompatibleVersion():
        _settle(link, const LinkIncompatible());
      case Unfinished():
        break;
    }
  }

  void _settle(_Link link, LinkState state) {
    link.timer?.cancel();
    link.timer = null;
    link.state = state;
    _onChanged();
  }

  void _scheduleRetry(_Link link) {
    link.failures++;
    if (link.failures >= failuresUntilUnreachable) {
      link.state = const LinkUnreachable();
    }
    final delay = Duration(
      seconds: min(1 << min(link.backoff, 5), maxRetryDelay.inSeconds),
    );
    link.backoff++;
    link.timer = Timer(delay, () => unawaited(_connect(link)));
    _log('${link.peer.label}: neuer Versuch in ${delay.inSeconds} s');
    _resolveAgain(link.peer.deviceId);
    _onChanged();
  }

  static String _describe(HandshakeResult result) => switch (result) {
    Trusted() => 'vertraut',
    Rejected(:final reason) => 'abgewiesen, ${reason.label}',
    IncompatibleVersion() => 'andere Protokollversion',
    Unfinished(:final reason) => 'nicht geprüft, $reason',
  };

  static String _describeDialError(Object error) => switch (error) {
    TimeoutException() => 'nicht erreichbar, Zeitüberschreitung',
    SocketException(:final osError?) => 'nicht erreichbar, ${osError.message}',
    _ => 'nicht erreichbar',
  };
}
