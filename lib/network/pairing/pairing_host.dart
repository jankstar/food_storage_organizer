import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../signaling/membership.dart';
import '../signaling/signed_text.dart';
import 'invitation.dart';
import 'pairing_cipher.dart';
import 'pairing_messages.dart';

enum _Phase { open, asked, accepted, declined, ended }

class _Offer {
  _Offer(this.invitation, this.cipher);

  final Invitation invitation;
  final PairingCipher cipher;
  _Phase phase = _Phase.open;
  int failures = 0;
  PairRequest? request;

  /// The answer to [request], repeated word for word if it got lost (S-05).
  Uint8List? answer;

  bool isExpired(DateTime now) => !now.isBefore(invitation.expiresAt);
  bool get isWaiting => phase == _Phase.open || phase == _Phase.asked;
}

/// What to do after a received message.
sealed class HostStep {
  const HostStep();
}

/// Send [payload] and close the connection.
class HostAnswer extends HostStep {
  const HostAnswer(this.payload);

  final Uint8List payload;
}

/// Ask the user, and keep the connection open.
class HostAsk extends HostStep {
  const HostAsk(this.request);

  final PairRequest request;
}

/// The sender does not know an invitation of this device, or the message is
/// not valid.
class HostFailure extends HostStep {
  const HostFailure();
}

/// The side of the pairing that admits another device (S-01 to S-05). Knows
/// neither sockets nor timers.
class PairingHost {
  PairingHost({required this.identity, required this.householdId});

  /// How long an invitation is valid, and how many failures end it (S-02).
  static const lifetime = Duration(minutes: 5);
  static const maxFailures = 5;

  final DeviceIdentity identity;
  final String householdId;

  /// All invitations since the start of the app, newest last. The old ones only
  /// serve to tell encrypted that they are not valid any more (S-02).
  final List<_Offer> _offers = [];

  bool get hasInvitations => _offers.isNotEmpty;

  /// The newest invitation as long as a device may use it.
  Invitation? get invitation =>
      _current?.isWaiting ?? false ? _current!.invitation : null;

  /// The device that waits for the decision of the user.
  PairRequest? get request =>
      _current?.phase == _Phase.asked ? _current!.request : null;

  /// Whether the newest invitation ended because of too many failures.
  bool get isLocked => (_current?.failures ?? 0) >= maxFailures;

  _Offer? get _current => _offers.lastOrNull;

  /// Creates an invitation, which replaces the previous one. Its request, if
  /// any, has to be answered with [end] before.
  Future<Invitation> invite(DateTime now, {Random? random}) async {
    if (request != null) throw StateError('A request is not answered');
    final invitation = Invitation.create(
      householdId: householdId,
      deviceId: identity.deviceId,
      publicKey: await identity.keyPair.extractPublicKey(),
      expiresAt: now.add(lifetime),
      random: random,
    );
    final offer = _Offer(
      invitation,
      await PairingCipher.create(invitation.secret),
    );
    _endCurrent();
    _offers.add(offer);
    return invitation;
  }

  Future<HostStep> receive(Uint8List payload, DateTime now) async {
    final envelope = _decode(payload);
    if (envelope == null || envelope['type'] != PairRequest.type) {
      return _fail();
    }
    for (final offer in _offers.reversed.toList()) {
      final signed = await offer.cipher.openRequest(envelope);
      if (signed == null) continue;
      final request = PairRequest.tryParse(
        decodeJsonObject(signed.body),
        to: identity.deviceId,
      );
      // Proves that the sender has the private key.
      if (request == null ||
          !await signed.verify(SigningPurpose.message, request.publicKey)) {
        return _fail();
      }
      return _handle(offer, request, now);
    }
    return _fail();
  }

  Future<HostStep> _handle(
    _Offer offer,
    PairRequest request,
    DateTime now,
  ) async {
    if (offer.isWaiting && offer.isExpired(now)) offer.phase = _Phase.ended;
    final isSame = offer.request?.isSame(request) ?? false;
    final PairRejectReason reason;
    switch (offer.phase) {
      case _Phase.open:
        offer
          ..request = request
          ..phase = _Phase.asked;
        return HostAsk(request);
      case _Phase.asked:
        // The same device may have started again.
        if (offer.request!.isFromSameDevice(request)) {
          offer.request = request;
          return HostAsk(request);
        }
        reason = PairRejectReason.used;
      case _Phase.accepted:
        if (isSame && !offer.isExpired(now)) return HostAnswer(offer.answer!);
        reason = isSame ? PairRejectReason.expired : PairRejectReason.used;
      case _Phase.declined:
        reason = isSame ? PairRejectReason.declined : PairRejectReason.used;
      case _Phase.ended:
        reason = PairRejectReason.expired;
    }
    return HostAnswer(await _reject(offer, request, reason));
  }

  /// Admits the waiting device. [store] gets its certificate, saves the device
  /// and returns the lists for the answer. If it fails, the request keeps
  /// waiting.
  Future<Uint8List> accept(
    Future<({List<MemberInfo> members, List<DeviceInfo> devices})> Function(
      PairRequest request,
      SignedText certificate,
    )
    store,
  ) async {
    final offer = _current!;
    final request = offer.request!;
    if (offer.phase != _Phase.asked) throw StateError('No request');
    final chain = await identity.admit(request.deviceId, request.publicKey);
    final lists = await store(request, chain.first);
    final accept = PairAccept(
      householdId: householdId,
      chain: chain,
      founder: identity.founder,
      members: lists.members,
      devices: lists.devices,
    );
    // The device may have asked again in the meantime.
    final latest = offer.request!;
    final answer = await _seal(offer, latest, PairAccept.type, accept.toJson());
    offer
      ..request = latest
      ..answer = answer
      ..phase = _Phase.accepted;
    return answer;
  }

  /// Refuses the waiting device. The invitation is used up.
  Future<Uint8List> decline() {
    final offer = _current!;
    if (offer.phase != _Phase.asked) throw StateError('No request');
    offer.phase = _Phase.declined;
    return _reject(offer, offer.request!, PairRejectReason.declined);
  }

  /// Ends the invitation. Returns the answer for a waiting device.
  Future<Uint8List?> end() async {
    final offer = _current;
    final waiting = request;
    _endCurrent();
    return waiting == null
        ? null
        : _reject(offer!, waiting, PairRejectReason.expired);
  }

  void _endCurrent() {
    if (_current case final offer? when offer.isWaiting) {
      offer.phase = _Phase.ended;
    }
  }

  /// A device that already asked is not affected by the failures of others.
  HostFailure _fail() {
    if (_current case final offer? when offer.phase == _Phase.open) {
      if (++offer.failures >= maxFailures) offer.phase = _Phase.ended;
    }
    return const HostFailure();
  }

  Future<Uint8List> _reject(
    _Offer offer,
    PairRequest request,
    PairRejectReason reason,
  ) => _seal(offer, request, PairRejectReason.type, {'reason': reason.name});

  Future<Uint8List> _seal(
    _Offer offer,
    PairRequest request,
    String type,
    Map<String, Object?> content,
  ) async => offer.cipher.sealReply(
    type,
    await SignedText.sign(
      SigningPurpose.message,
      jsonEncode({
        ...content,
        'type': type,
        'from': identity.deviceId,
        'to': request.deviceId,
        'nonce': request.nonce,
      }),
      identity.keyPair,
    ),
  );

  static Map<String, Object?>? _decode(Uint8List payload) {
    try {
      return decodeJsonObject(utf8.decode(payload));
    } on FormatException {
      return null;
    }
  }
}
