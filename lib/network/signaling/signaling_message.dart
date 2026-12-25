/// Why a device ends a connection on purpose (S-53).
enum ByeReason { user, paused }

/// Message exchanged after both sides are trusted, to set up WebRTC (S-23).
/// Always sent signed.
sealed class SignalingMessage {
  const SignalingMessage();

  String get type;

  Map<String, Object?> get data => const {};

  /// Reads the content of a verified message. Returns null if the type is
  /// unknown or a value is missing or malformed. The values are checked here
  /// because the native side does not tolerate wrong types.
  static SignalingMessage? tryParse(Map<String, Object?> json) =>
      switch (json) {
        {'type': 'offer', 'sdp': final String sdp} when sdp.isNotEmpty => Offer(
          sdp,
        ),
        {'type': 'answer', 'sdp': final String sdp} when sdp.isNotEmpty =>
          Answer(sdp),
        {
          'type': 'candidate',
          'candidate': final String candidate,
          'mid': final String mid,
          'line': final int line,
        }
            when candidate.isNotEmpty && line >= 0 && line < 1 << 16 =>
          Candidate(candidate, mid: mid, line: line),
        {'type': 'done'} => const Done(),
        {'type': 'bye', 'reason': 'user'} => const Bye(ByeReason.user),
        {'type': 'bye', 'reason': 'paused'} => const Bye(ByeReason.paused),
        _ => null,
      };
}

class Offer extends SignalingMessage {
  const Offer(this.sdp);

  final String sdp;

  @override
  String get type => 'offer';

  @override
  Map<String, Object?> get data => {'sdp': sdp};
}

class Answer extends SignalingMessage {
  const Answer(this.sdp);

  final String sdp;

  @override
  String get type => 'answer';

  @override
  Map<String, Object?> get data => {'sdp': sdp};
}

/// A network address under which the sender may be reached.
class Candidate extends SignalingMessage {
  const Candidate(this.candidate, {required this.mid, required this.line});

  final String candidate;
  final String mid;
  final int line;

  @override
  String get type => 'candidate';

  @override
  Map<String, Object?> get data => {
    'candidate': candidate,
    'mid': mid,
    'line': line,
  };
}

/// The data channel of the sender is open (S-45).
class Done extends SignalingMessage {
  const Done();

  @override
  String get type => 'done';
}

/// The sender ends the setup on purpose, or refuses it (S-38, S-47).
class Bye extends SignalingMessage {
  const Bye(this.reason);

  final ByeReason reason;

  @override
  String get type => 'bye';

  @override
  Map<String, Object?> get data => {'reason': reason.name};
}
