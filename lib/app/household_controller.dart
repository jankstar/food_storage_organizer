import 'dart:async';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

import '../core/uuid.dart';
import '../data/db/database_backup.dart';
import '../data/repositories/household.dart';
import '../data/repositories/household_repository.dart';
import '../network/discovery/discovery_controller.dart';
import '../network/discovery/discovery_service.dart';
import '../network/discovery/peer.dart';
import '../network/discovery/service_txt.dart';
import '../network/pairing/invitation.dart';
import '../network/pairing/pairing_guest.dart';
import '../network/pairing/pairing_host.dart';
import '../network/pairing/pairing_inviter.dart';
import '../network/pairing/pairing_joiner.dart';
import '../network/pairing/pairing_messages.dart';
import '../network/signaling/connect_policy.dart';
import '../network/signaling/connection.dart';
import '../network/signaling/handshake.dart';
import '../network/signaling/handshake_result.dart';
import '../network/signaling/incoming_verification.dart';
import '../network/signaling/membership.dart';
import '../network/signaling/verification.dart';

/// Access to the local network. Tests replace it.
class HouseholdNetwork {
  const HouseholdNetwork({
    required this.createSearch,
    required this.dial,
    required this.createDiscovery,
  });

  /// For looking for the inviting device.
  final DiscoveryService Function() createSearch;
  final Dial dial;
  final DiscoveryController Function(
    ServiceTxt own,
    Verify verify,
    ConnectMode connectMode,
  )
  createDiscovery;
}

/// Progress of joining a household (B-57).
sealed class JoinState {
  const JoinState();
}

class JoinSearching extends JoinState {
  const JoinSearching();
}

/// The user of the other device has to decide.
class JoinAsking extends JoinState {
  const JoinAsking();
}

class JoinFailed extends JoinState {
  const JoinFailed(this.failure);

  final JoinFailure failure;
}

/// The place of this device in a household: creates or joins one, and runs the
/// connections as soon as there is one. Without a household nothing is
/// announced, searched or accepted (S-49).
class HouseholdController extends ChangeNotifier {
  HouseholdController({
    required this.deviceId,
    required this.platform,
    required this.repository,
    required this._backup,
    required this._network,
    required this._loadKey,
    this._connectMode = ConnectMode.automatic,
    this._now = DateTime.now,
  });

  final String deviceId;
  final PeerPlatform platform;
  final HouseholdRepository repository;
  final DatabaseBackup _backup;
  final HouseholdNetwork _network;

  /// Reads the key again after an error. Null if that fails, too.
  final Future<SimpleKeyPair?> Function() _loadKey;
  final DateTime Function() _now;

  SimpleKeyPair? _keyPair;
  ConnectMode _connectMode;
  DiscoveryController? _discovery;
  PairingInviter? _inviter;
  PairingJoiner? _joiner;
  JoinState? _joinState;
  StreamSubscription<Set<String>>? _removedChanges;
  Set<String> _removed = const {};
  bool _isActive = false;
  bool _isDisposed = false;

  /// Increases with every attempt to join, so that late results are dropped.
  int _attempt = 0;

  /// Whether the key of this device is available. Without it there are no
  /// connections (A-23).
  bool get hasKey => _keyPair != null;

  /// Null without a household or key.
  DiscoveryController? get discovery => _discovery;
  PairingInviter? get inviter => _inviter;

  /// Null when not joining.
  JoinState? get joinState => _joinState;

  /// Uses key and household as found at the start of the app.
  void open(SimpleKeyPair? keyPair, StoredHousehold? household) {
    _keyPair = keyPair;
    if (household != null) _connectAs(household);
  }

  /// Tries to read the key again.
  Future<void> retryKey() async {
    if (hasKey) return;
    final keyPair = await _loadKey();
    if (keyPair == null || hasKey || _isDisposed) return;
    open(keyPair, await repository.load());
    _notify();
  }

  set connectMode(ConnectMode mode) {
    _connectMode = mode;
    _discovery?.connectMode = mode;
  }

  void resume() {
    if (_isActive || _isDisposed) return;
    _isActive = true;
    _discovery?.resume();
    _joiner?.resume();
  }

  void pause() {
    if (!_isActive) return;
    _isActive = false;
    _discovery?.pause();
    _inviter?.pause();
    _joiner?.pause();
  }

  /// Creates a household. All data of this device become part of it (S-08).
  Future<void> create({
    required String memberName,
    required String deviceName,
  }) async {
    final id = generateUuid();
    final identity = await DeviceIdentity.found(
      deviceId: deviceId,
      householdHash: householdHashOf(id),
      keyPair: _keyPair!,
    );
    final household = await repository.create(
      id: id,
      identity: identity,
      memberName: memberName,
      deviceName: deviceName,
      platform: platform,
    );
    _connectAs(household);
    _notify();
  }

  /// Asks to join the household of [invitation]. The result is in [joinState];
  /// after success, there is a [discovery].
  Future<void> join(
    Invitation invitation, {
    required String deviceName,
    required bool startEmpty,
  }) async {
    if (_isSaving) return;
    final cancelled = cancelJoin();
    final attempt = ++_attempt;
    _setJoinState(const JoinSearching());
    await cancelled;
    if (attempt != _attempt) return;
    // Before asking, so that a full disk is noticed in time (A-15).
    final File copy;
    try {
      copy = await _backup.create();
    } catch (_) {
      if (attempt == _attempt) {
        _setJoinState(const JoinFailed(JoinFailure.backup));
      }
      return;
    }
    final guest = await PairingGuest.create(
      invitation: invitation,
      deviceId: deviceId,
      name: deviceName,
      platform: platform,
      keyPair: _keyPair!,
    );
    if (attempt != _attempt) return _backup.discard(copy);
    late final PairingJoiner joiner;
    void fail(JoinFailure failure) {
      if (attempt == _attempt) _setJoinState(JoinFailed(failure));
    }

    joiner = PairingJoiner(
      guest: guest,
      service: _network.createSearch(),
      dial: _network.dial,
      onFailed: (failure) {
        fail(failure);
        unawaited(_backup.discard(copy));
      },
      onAccepted: (accept) => unawaited(
        _save(accept, copy, joiner, startEmpty: startEmpty).catchError((
          Object _,
        ) {
          fail(JoinFailure.notSaved);
        }),
      ),
    );
    joiner.addListener(() {
      if (attempt != _attempt || _joinState is JoinFailed) return;
      _setJoinState(
        joiner.isAsking ? const JoinAsking() : const JoinSearching(),
      );
    });
    _joiner = joiner;
    _discardOnCancel = copy;
    if (_isActive) joiner.resume();
  }

  /// Copy to delete if joining is cancelled.
  File? _discardOnCancel;

  /// Gives up joining. Nothing was changed.
  Future<void> cancelJoin() async {
    // Being saved: it is too late, and will succeed or fail soon.
    if (_isSaving) return;
    _attempt++;
    final joiner = _joiner;
    final copy = _discardOnCancel;
    _joiner = null;
    _discardOnCancel = null;
    _setJoinState(null);
    if (joiner != null) {
      await joiner.close();
      joiner.dispose();
    }
    if (copy != null) await _backup.discard(copy);
  }

  bool _isSaving = false;

  Future<void> _save(
    PairAccept accept,
    File copy,
    PairingJoiner joiner, {
    required bool startEmpty,
  }) async {
    if (_isSaving) return;
    _isSaving = true;
    try {
      // The user may have changed something while waiting. The copy has to
      // contain it, too.
      final File latest;
      try {
        latest = await _backup.create();
      } catch (_) {
        _setJoinState(const JoinFailed(JoinFailure.backup));
        await _backup.discard(copy);
        return;
      }
      await _backup.discard(copy);
      _discardOnCancel = null;
      final StoredHousehold household;
      try {
        household = await repository.join(accept, startEmpty: startEmpty);
      } catch (_) {
        await _backup.discard(latest);
        rethrow;
      }
      await _backup.prune().catchError((Object _) {});
      // The search ends before the next one begins.
      await joiner.close();
      joiner.dispose();
      _joiner = null;
      _joinState = null;
      _connectAs(household);
      _notify();
    } finally {
      _isSaving = false;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _isActive = false;
    unawaited(_removedChanges?.cancel());
    _joiner?.dispose();
    _inviter?.dispose();
    _discovery?.dispose();
    super.dispose();
  }

  /// Takes on the identity in [household], without a restart of the app.
  void _connectAs(StoredHousehold household) {
    final keyPair = _keyPair;
    if (keyPair == null || _isDisposed || _discovery != null) return;
    final identity = DeviceIdentity(
      deviceId: deviceId,
      householdHash: householdHashOf(household.id),
      keyPair: keyPair,
      chain: household.chain,
      founder: household.founder,
    );
    _removedChanges = repository.watchRemoved().listen((ids) => _removed = ids);
    final inviter = _inviter = PairingInviter(
      PairingHost(identity: identity, householdId: household.id),
      store: repository.admit,
      now: _now,
    );
    Verification check(
      ByteConnection connection,
      DeviceCheck Function(String deviceId) checkDevice,
      bool Function(String deviceId) isManual,
    ) => HandshakeVerification(
      connection,
      Handshake(
        identity: identity,
        checkDevice: checkDevice,
        isManual: isManual,
        isRemoved: (deviceId) => _removed.contains(deviceId),
      ),
    );
    final discovery = _discovery = _network.createDiscovery(
      ServiceTxt(
        version: protocolVersion,
        householdHash: identity.householdHash,
        deviceId: deviceId,
        platform: platform,
      ),
      (connection, checkDevice, isManual, {required isIncoming}) {
        final verification = isIncoming && inviter.hasInvitations
            ? IncomingVerification(
                connection,
                check: (connection) => check(connection, checkDevice, isManual),
                pair: inviter.handle,
              )
            : check(connection, checkDevice, isManual);
        unawaited(verification.result.then(_onVerified));
        return verification;
      },
      _connectMode,
    );
    if (_isActive) discovery.resume();
  }

  /// Adds a device that this one did not know yet (S-06).
  void _onVerified(HandshakeResult result) {
    if (result case Trusted(:final peer?, :final certificate?)) {
      unawaited(
        // It is tried again with the next connection.
        repository.addUnknown(peer, certificate).catchError((Object _) {}),
      );
    }
  }

  void _setJoinState(JoinState? state) {
    _joinState = state;
    _notify();
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }
}
