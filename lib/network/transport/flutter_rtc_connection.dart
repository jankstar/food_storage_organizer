import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../signaling/signaling_message.dart';
import 'rtc_connection.dart';

/// [RtcConnection] based on flutter_webrtc. Uses neither microphone nor
/// camera.
class FlutterRtcConnection implements RtcConnection {
  FlutterRtcConnection._(this._connection, this._events) {
    _connection
      ..onIceCandidate = _onCandidate
      ..onConnectionState = _onConnectionState
      ..onDataChannel = (channel) {
        if (channel.label == dataChannelLabel) _useChannel(channel);
      };
  }

  static Future<RtcConnection> create(RtcEvents events) async =>
      FlutterRtcConnection._(
        await createPeerConnection({
          // Local network only (S-30).
          'iceServers': <Map<String, dynamic>>[],
          'sdpSemantics': 'unified-plan',
        }),
        events,
      );

  /// Without this, the plugin asks to receive audio and video (S-31).
  static const Map<String, dynamic> _noMedia = {
    'mandatory': <String, dynamic>{},
    'optional': <dynamic>[],
  };

  final RTCPeerConnection _connection;
  final RtcEvents _events;
  RTCDataChannel? _channel;
  bool _isOpen = false;
  bool _isClosed = false;

  @override
  Future<String> createOffer() async {
    final channel = await _connection.createDataChannel(
      dataChannelLabel,
      RTCDataChannelInit()
        ..ordered = true
        // Lets WebRTC choose the number.
        ..id = -1,
    );
    if (_isClosed) {
      // Released while the channel was being created.
      await channel.close();
      throw StateError('Closed');
    }
    _useChannel(channel);
    final offer = await _connection.createOffer(_noMedia);
    await _connection.setLocalDescription(offer);
    return offer.sdp!;
  }

  @override
  Future<String> acceptOffer(String sdp) async {
    await _connection.setRemoteDescription(RTCSessionDescription(sdp, 'offer'));
    final answer = await _connection.createAnswer(_noMedia);
    await _connection.setLocalDescription(answer);
    return answer.sdp!;
  }

  @override
  Future<void> acceptAnswer(String sdp) =>
      _connection.setRemoteDescription(RTCSessionDescription(sdp, 'answer'));

  @override
  Future<void> addCandidate(Candidate candidate) => _connection.addCandidate(
    RTCIceCandidate(candidate.candidate, candidate.mid, candidate.line),
  );

  @override
  Future<void> send(Uint8List bytes) async {
    final channel = _channel;
    if (channel == null || _isClosed) throw StateError('Not connected');
    await channel.send(RTCDataChannelMessage.fromBinary(bytes));
  }

  @override
  Future<void> close() async {
    if (_isClosed) return;
    _isClosed = true;
    // Also closes the data channel.
    await _connection.dispose();
  }

  void _useChannel(RTCDataChannel channel) {
    _channel = channel;
    channel
      ..onDataChannelState = _onChannelState
      ..onMessage = _onMessage;
    // A channel opened by the other side is ready when it is reported.
    if (channel.state case final state?) _onChannelState(state);
  }

  void _onChannelState(RTCDataChannelState state) {
    if (_isClosed) return;
    switch (state) {
      case RTCDataChannelState.RTCDataChannelOpen:
        if (_isOpen) return;
        _isOpen = true;
        _events.onOpen();
      case RTCDataChannelState.RTCDataChannelClosed:
        _events.onClosed();
      case RTCDataChannelState.RTCDataChannelConnecting:
      case RTCDataChannelState.RTCDataChannelClosing:
        break;
    }
  }

  void _onConnectionState(RTCPeerConnectionState state) {
    if (_isClosed) return;
    // "Disconnected" may recover by itself. If not, "failed" follows.
    if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
        state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
      _events.onClosed();
    }
  }

  void _onCandidate(RTCIceCandidate candidate) {
    final RTCIceCandidate(candidate: text, :sdpMid, :sdpMLineIndex) = candidate;
    // An empty text marks the end of the candidates.
    if (_isClosed || text == null || text.isEmpty) return;
    if (sdpMid == null || sdpMLineIndex == null) return;
    _events.onCandidate(Candidate(text, mid: sdpMid, line: sdpMLineIndex));
  }

  void _onMessage(RTCDataChannelMessage message) {
    if (_isClosed) return;
    Uint8List? bytes;
    try {
      bytes = message.isBinary ? message.binary : utf8.encode(message.text);
    } on TypeError {
      // The plugin passes null for text that is not valid UTF-8.
    }
    _events.onMessage(bytes);
  }
}
