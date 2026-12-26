import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../signaling/connection.dart';
import '../signaling/framing.dart';
import '../signaling/signed_text.dart';
import 'invitation.dart';
import 'pairing_host.dart';
import 'pairing_messages.dart';

/// Who a new device belongs to (S-04).
sealed class DeviceOwner {
  const DeviceOwner();
}

class ExistingMember extends DeviceOwner {
  const ExistingMember(this.memberId);

  final String memberId;
}

class NewMember extends DeviceOwner {
  const NewMember(this.name);

  final String name;
}

/// Saves an admitted device and returns the lists for it.
typedef StoreAdmitted =
    Future<({List<MemberInfo> members, List<DeviceInfo> devices})> Function(
      PairRequest request,
      SignedText certificate,
      DeviceOwner owner,
    );

/// Runs a [PairingHost] over connections, and ends invitations in time.
class PairingInviter extends ChangeNotifier {
  PairingInviter(this._host, {required this._store, this._now = DateTime.now});

  final PairingHost _host;
  final StoreAdmitted _store;
  final DateTime Function() _now;

  Timer? _expiry;

  /// The connection over which the waiting device has asked.
  ByteConnection? _waiting;
  bool _isStoring = false;
  bool _isDisposed = false;

  bool get hasInvitations => _host.hasInvitations;

  /// Whether another device could be admitted at all (S-48).
  bool get canAdmit => _host.identity.canAdmit;

  /// Null once it has ended.
  Invitation? get invitation => _host.invitation;

  /// The device that waits for a decision.
  PairRequest? get request => _host.request;
  bool get isLocked => _host.isLocked;

  Duration get remaining {
    final expiresAt = invitation?.expiresAt;
    if (expiresAt == null) return Duration.zero;
    final left = expiresAt.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Creates an invitation, which replaces the previous one (S-02).
  Future<void> invite() async {
    await end();
    await _host.invite(_now());
    _watchExpiry();
    _notify();
  }

  /// Ends the invitation. A waiting device is told.
  Future<void> end() async {
    if (_isStoring) return;
    _expiry?.cancel();
    _expiry = null;
    final answer = _host.end();
    _notify();
    if (await answer case final payload?) _answer(payload);
  }

  /// Admits the waiting device. Throws if it cannot be saved; then it keeps
  /// waiting.
  Future<void> accept(DeviceOwner owner) async {
    if (_isStoring) return;
    _isStoring = true;
    try {
      _answer(
        await _host.accept(
          (request, certificate) => _store(request, certificate, owner),
        ),
      );
    } finally {
      _isStoring = false;
      _checkExpiry();
      _notify();
    }
  }

  Future<void> decline() async {
    if (_isStoring) return;
    final answer = _host.decline();
    _notify();
    _answer(await answer);
  }

  /// Takes over an incoming connection that begins with `pair_request`.
  void handle(ByteConnection connection) {
    final decoder = FrameDecoder();
    late final StreamSubscription<Uint8List> subscription;
    subscription = connection.input.listen(
      (chunk) {
        try {
          final frames = decoder.add(chunk).iterator;
          if (!frames.moveNext()) return;
          // Nothing else is expected on this connection.
          subscription.onData((_) {});
          unawaited(_receive(connection, frames.current));
        } on FrameException {
          connection.abort();
        }
      },
      onError: (Object _) => _lost(connection),
      onDone: () => _lost(connection),
    );
  }

  /// Drops the open connection, as the system does in the background (S-34).
  /// The request stays, because the other device asks again.
  void pause() {
    _waiting?.abort();
    _waiting = null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _expiry?.cancel();
    pause();
    super.dispose();
  }

  Future<void> _receive(ByteConnection connection, Uint8List payload) async {
    switch (await _host.receive(payload, _now())) {
      case HostAnswer(:final payload):
        _finish(connection, payload);
      case HostAsk():
        final previous = _waiting;
        _waiting = connection;
        previous?.abort();
      case HostFailure():
        // Not encrypted, since the sender does not know the secret (S-21).
        _finish(
          connection,
          utf8.encode(jsonEncode({'type': 'error', 'reason': 'invitation'})),
        );
    }
    _notify();
  }

  void _lost(ByteConnection connection) {
    connection.abort();
    if (_waiting == connection) _waiting = null;
  }

  /// Without a connection, the device gets the answer when it asks again.
  void _answer(Uint8List payload) {
    final connection = _waiting;
    _waiting = null;
    if (connection != null) _finish(connection, payload);
  }

  void _finish(ByteConnection connection, Uint8List payload) {
    connection.send(encodeFrame(payload));
    unawaited(connection.finish());
  }

  void _watchExpiry() {
    _expiry?.cancel();
    _expiry = Timer(remaining, _checkExpiry);
  }

  void _checkExpiry() {
    if (_isStoring || invitation == null || _isDisposed) return;
    if (remaining > Duration.zero) {
      // Woken too early, for example after the device was asleep.
      _watchExpiry();
    } else {
      unawaited(end());
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }
}
