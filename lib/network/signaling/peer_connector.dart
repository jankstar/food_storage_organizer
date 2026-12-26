import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../discovery/peer.dart';
import '../log_texts.dart';
import 'connection.dart';
import 'handshake.dart';
import 'handshake_result.dart';
import 'signaling_channel.dart';
import 'verification.dart';

/// Result of checking a visible peer (B-74).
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

/// Failed three times in a row. Attempts may go on.
class LinkUnreachable extends LinkState {
  const LinkUnreachable();
}

/// Connection state of one appearance of a peer. A peer that disappears and
/// comes back gets a new object, so late results of the old one are dropped.
class _Link {
  _Link(this.peer);

  Peer peer;
  LinkState state = const LinkUnchecked();

  /// Whether a connection is wanted and not there yet.
  bool isRequested = false;

  /// Whether the user asked for it.
  bool isRequestedByUser = false;

  /// Rounds that may still fail. Null means no limit.
  int? roundsLeft;

  /// Whether the peer has the first move (S-24).
  bool isPeerFirst = false;
  bool isDialing = false;

  /// Failures in a row.
  int failures = 0;

  /// Exponent of the next waiting time.
  int backoff = 0;
  Timer? timer;

  /// Stops the outgoing connection of the moment.
  void Function()? cancelDial;

  /// Rejected and incompatible peers are not contacted again (S-29).
  bool get isExcluded => switch (state) {
    LinkRejected() || LinkIncompatible() => true,
    LinkUnchecked() || LinkTrusted() || LinkUnreachable() => false,
  };

  void stopWaiting() {
    timer?.cancel();
    timer = null;
  }

  void drop() {
    isRequested = false;
    isRequestedByUser = false;
    roundsLeft = null;
    stopWaiting();
  }

  void dispose() {
    drop();
    cancelDial?.call();
    cancelDial = null;
  }
}

/// Builds checked connections to visible peers and accepts theirs (S-24 to
/// S-35). Trusted connections are handed on; their fate is reported back with
/// [connected] and [setupFailed].
///
/// It does not decide when to connect: someone else calls [request] or
/// [connectNow].
class PeerConnector {
  PeerConnector({
    required this.ownDeviceId,
    required this._dial,
    required this._verify,
    required this._isBusy,
    required this._onTrusted,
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

  /// Rounds after the user asked for a connection in button mode (S-37).
  static const roundsForUser = 3;

  /// Incoming connections that may be unverified at once (S-35).
  static const maxUnverified = 8;

  final String ownDeviceId;
  final Dial _dial;
  final Verify _verify;

  /// Whether a trusted connection to the device is being set up or in use.
  final bool Function(String deviceId) _isBusy;
  final void Function(
    Peer peer,
    SignalingChannel channel, {
    required bool isOutgoing,
    required bool isManual,
  })
  _onTrusted;
  final void Function(String deviceId) _resolveAgain;
  final void Function(String message) _log;
  final void Function() _onChanged;

  final Map<String, _Link> _links = {};
  final Set<Verification> _incoming = {};
  bool _isActive = false;

  LinkState stateOf(String deviceId) =>
      _links[deviceId]?.state ?? const LinkUnchecked();

  /// Whether attempts the user asked for are under way.
  bool isConnectingForUser(String deviceId) =>
      _links[deviceId]?.isRequestedByUser ?? false;

  bool get hasUnreachable =>
      _links.values.any((link) => link.state is LinkUnreachable);

  void start() => _isActive = true;

  /// Ends all checks, attempts and waiting times (S-34).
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

  /// Asks for a connection that is kept trying without limit. After a lost
  /// connection, the first attempt waits a moment.
  void request(String deviceId, {bool afterLoss = false}) {
    final link = _links[deviceId];
    if (link == null || link.isExcluded) return;
    if (link.isRequested) {
      link.roundsLeft = null;
      return;
    }
    link.isRequested = true;
    link.roundsLeft = null;
    link.isPeerFirst = ownDeviceId.compareTo(deviceId) > 0;
    // [setupFailed] continues if need be.
    if (_isLinkBusy(link)) return;
    if (link.isPeerFirst) {
      _waitForPeer(link);
    } else if (afterLoss) {
      _scheduleRound(link);
    } else {
      unawaited(_connect(link));
    }
  }

  /// Connects at once because the user asked for it (S-37).
  void connectNow(String deviceId, {required bool isUnlimited}) {
    final link = _links[deviceId];
    if (link == null || link.isExcluded) return;
    link
      ..stopWaiting()
      ..isRequested = true
      ..isRequestedByUser = true
      ..roundsLeft = isUnlimited ? null : roundsForUser
      ..isPeerFirst = false
      ..failures = 0
      ..backoff = 0;
    if (link.state is LinkUnreachable) link.state = const LinkUnchecked();
    _onChanged();
    unawaited(_connect(link));
  }

  /// Tries all unreachable peers again without waiting.
  void retryUnreachable({required bool isUnlimited}) {
    for (final link in _links.values.toList()) {
      if (link.state is LinkUnreachable) {
        connectNow(link.peer.deviceId, isUnlimited: isUnlimited);
      }
    }
  }

  /// Gives up a wanted connection.
  void cancel(String deviceId) {
    final link = _links[deviceId];
    if (link == null) return;
    link.dispose();
    _onChanged();
  }

  /// Ends the attempts nobody asked for, after switching to button mode. A
  /// round that has begun may finish.
  void cancelAutomatic() {
    for (final link in _links.values) {
      if (!link.isRequestedByUser) {
        link.drop();
      } else {
        link.roundsLeft ??= roundsForUser;
      }
    }
    _onChanged();
  }

  /// The handed on connection is in use.
  void connected(String deviceId) {
    final link = _links[deviceId];
    if (link == null) return;
    link
      ..drop()
      ..backoff = 0;
    _onChanged();
  }

  /// The handed on connection never came into use (S-33).
  void setupFailed(String deviceId) {
    final link = _links[deviceId];
    if (link == null || !link.isRequested || link.isDialing) return;
    link.stopWaiting();
    if (link.isPeerFirst) {
      _waitForPeer(link);
    } else {
      _roundFailed(link);
    }
  }

  /// The peer sent an invalid signature later on, or refused this device.
  void reject(String deviceId, RejectReason reason) {
    if (_links[deviceId] case final link?) {
      _log('${link.peer.label}: abgewiesen, ${reason.logText}');
      _exclude(link, LinkRejected(reason));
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
    final verification = _verify(
      connection,
      (deviceId) {
        link = _links[deviceId];
        return switch (link?.state) {
          null => DeviceCheck.unknown,
          LinkRejected() => DeviceCheck.alreadyRejected,
          _ => DeviceCheck.accepted,
        };
      },
      isConnectingForUser,
      isIncoming: true,
    );
    _incoming.add(verification);
    unawaited(
      verification.result.then((result) {
        final wasStopped = !_incoming.remove(verification);
        final current = link;
        final from = 'von ${connection.remoteAddress}';
        if (current != null && _isCurrent(current) && !wasStopped) {
          _apply(current, verification, result, from, isOutgoing: false);
          return;
        }
        if (result is Trusted) verification.channel.abort();
        if (current == null && !wasStopped) {
          _log('Eingehend $from: ${_describe(result)}');
        }
      }),
    );
  }

  bool _isCurrent(_Link link) => identical(_links[link.peer.deviceId], link);

  bool _isLinkBusy(_Link link) => _isBusy(link.peer.deviceId);

  void _waitForPeer(_Link link) {
    link.timer = Timer(waitForPeer, () {
      link.isPeerFirst = false;
      if (!_isLinkBusy(link)) {
        _log(
          '${link.peer.label}: keine Verbindung nach '
          '${waitForPeer.inSeconds} s, eigener Versuch',
        );
      }
      unawaited(_connect(link));
    });
  }

  /// One round over all addresses of the peer.
  Future<void> _connect(_Link link) async {
    link.timer = null;
    // While busy, [connected] or [setupFailed] decides what comes next.
    if (link.isDialing || link.isExcluded || _isLinkBusy(link)) return;
    if (!_isCurrent(link)) return;
    link.isDialing = true;
    await _dialAndVerify(link);
    if (!_isCurrent(link)) return;
    link.isDialing = false;
    link.cancelDial = null;
    if (link.isExcluded || !link.isRequested || _isLinkBusy(link)) return;
    _roundFailed(link);
  }

  /// Returns early if an incoming connection settles the matter first.
  Future<void> _dialAndVerify(_Link link) async {
    final port = link.peer.port;
    final addresses = dialOrder(link.peer.addresses);
    if (port == null || addresses.isEmpty) {
      _log('${link.peer.label}: keine erreichbare Adresse bekannt');
      return;
    }
    bool isObsolete() =>
        !_isCurrent(link) ||
        !link.isDialing ||
        link.isExcluded ||
        _isLinkBusy(link);

    for (final address in addresses) {
      var isCancelled = false;
      final pending = _dial(address, port);
      link.cancelDial = () {
        isCancelled = true;
        pending.cancel();
      };
      ByteConnection? connection;
      try {
        connection = await pending.connection.timeout(dialTimeout);
      } catch (error) {
        pending.cancel();
        if (_isCurrent(link) && !isCancelled) {
          _log(
            '${link.peer.label} zu $address: '
            '${_describeDialError(error)}',
          );
        }
      }
      if (isCancelled || isObsolete()) {
        connection?.abort();
        return;
      }
      if (connection == null) continue;

      final verification = _verify(
        connection,
        (deviceId) => deviceId == link.peer.deviceId
            ? DeviceCheck.accepted
            : DeviceCheck.mismatch,
        isConnectingForUser,
        isIncoming: false,
      );
      link.cancelDial = () {
        isCancelled = true;
        verification.cancel();
      };
      final result = await verification.result;
      if (isCancelled || !_isCurrent(link)) {
        if (result is Trusted) verification.channel.abort();
        return;
      }
      _apply(link, verification, result, 'zu $address', isOutgoing: true);
      return;
    }
  }

  void _apply(
    _Link link,
    Verification verification,
    HandshakeResult result,
    String route, {
    required bool isOutgoing,
  }) {
    final text = '${link.peer.label} $route: ${_describe(result)}';
    // A proven identity outweighs what happens on another connection.
    if (result is! Trusted && _isLinkBusy(link)) {
      _log('$text (bleibt vertraut)');
      return;
    }
    _log(text);
    // Anybody can connect and claim to be this device. So only a connection of
    // our own may exclude it (S-29).
    if (result is! Trusted && !isOutgoing) return;
    switch (result) {
      case Trusted(:final isManual):
        // It can be reached. What fails from here on is the setup of WebRTC.
        link.failures = 0;
        link.stopWaiting();
        link.state = const LinkTrusted();
        _onTrusted(
          link.peer,
          verification.channel,
          isOutgoing: isOutgoing,
          isManual: isManual,
        );
        _onChanged();
      case Rejected(:final reason):
        _exclude(link, LinkRejected(reason));
      case IncompatibleVersion():
        _exclude(link, const LinkIncompatible());
      case Unfinished():
        break;
    }
  }

  void _exclude(_Link link, LinkState state) {
    link
      ..drop()
      ..state = state;
    _onChanged();
  }

  void _roundFailed(_Link link) {
    link.failures++;
    if (link.failures >= failuresUntilUnreachable) {
      link.state = const LinkUnreachable();
    }
    if (link.roundsLeft case final rounds?) link.roundsLeft = rounds - 1;
    if (link.roundsLeft == 0) {
      link.drop();
      _log('${link.peer.label}: keine weiteren Versuche');
    } else {
      final delay = _scheduleRound(link);
      _log('${link.peer.label}: neuer Versuch in ${delay.inSeconds} s');
    }
    _resolveAgain(link.peer.deviceId);
    _onChanged();
  }

  /// Plans the next round after 1, 2, 4 and so on seconds (S-27).
  Duration _scheduleRound(_Link link) {
    final delay = Duration(
      seconds: min(1 << min(link.backoff, 5), maxRetryDelay.inSeconds),
    );
    link.backoff++;
    link.timer = Timer(delay, () => unawaited(_connect(link)));
    return delay;
  }

  static String _describe(HandshakeResult result) => switch (result) {
    Trusted() => 'vertraut',
    Rejected(:final reason) => 'abgewiesen, ${reason.logText}',
    IncompatibleVersion() => 'andere Protokollversion',
    Unfinished(:final reason) => 'nicht geprüft, $reason',
  };

  static String _describeDialError(Object error) => switch (error) {
    TimeoutException() => 'nicht erreichbar, Zeitüberschreitung',
    SocketException(:final osError?) => 'nicht erreichbar, ${osError.message}',
    _ => 'nicht erreichbar',
  };
}
