import 'dart:typed_data';

import '../signaling/signaling_message.dart';

/// Name of the data channel (S-31).
const String dataChannelLabel = 'sync';

/// What an [RtcConnection] reports.
class RtcEvents {
  const RtcEvents({
    required this.onCandidate,
    required this.onOpen,
    required this.onMessage,
    required this.onClosed,
  });

  final void Function(Candidate candidate) onCandidate;

  /// The data channel can be used.
  final void Function() onOpen;

  /// Null stands for a message that could not be read.
  final void Function(Uint8List? bytes) onMessage;

  /// The connection broke or was closed by the other side.
  final void Function() onClosed;
}

/// A WebRTC connection with one reliable, ordered data channel. Hides the
/// native side, so that everything above can be tested without it.
abstract interface class RtcConnection {
  /// Creates the data channel and returns the offer.
  Future<String> createOffer();

  /// Takes the offer of the other side and returns the answer.
  Future<String> acceptOffer(String sdp);

  Future<void> acceptAnswer(String sdp);

  /// Only allowed once the description of the other side is set (S-25).
  Future<void> addCandidate(Candidate candidate);

  Future<void> send(Uint8List bytes);

  /// Releases everything. Afterwards no events are reported.
  Future<void> close();
}

typedef CreateRtcConnection = Future<RtcConnection> Function(RtcEvents events);
