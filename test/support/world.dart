import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/discovery_controller.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:food_storage_organizer/network/signaling/connection.dart';
import 'package:food_storage_organizer/network/signaling/handshake.dart';
import 'package:food_storage_organizer/network/signaling/membership.dart';
import 'package:food_storage_organizer/network/signaling/signaling_message.dart';
import 'package:food_storage_organizer/network/signaling/verification.dart';
import 'package:food_storage_organizer/network/transport/rtc_connection.dart';
import 'package:food_storage_organizer/network/transport/sync_transport.dart';

import 'fakes.dart';
import 'identities.dart';

/// One end of a TCP connection in memory.
class _Pipe implements ByteConnection {
  _Pipe(this._world, this.remoteAddress);

  static (_Pipe, _Pipe) pair(
    World world,
    String clientAddress,
    String serverAddress,
  ) {
    final client = _Pipe(world, serverAddress);
    final server = _Pipe(world, clientAddress);
    client._other = server;
    server._other = client;
    return (client, server);
  }

  final World _world;
  @override
  final String remoteAddress;
  late final _Pipe _other;
  final StreamController<Uint8List> _input = StreamController();
  bool isClosed = false;

  @override
  Stream<Uint8List> get input => _input.stream;

  @override
  void send(List<int> bytes) {
    final isLost =
        _world.losesGoodbyes &&
        utf8.decode(bytes, allowMalformed: true).contains('bye');
    if (!isClosed && !_other.isClosed && !isLost) {
      _other._input.add(Uint8List.fromList(bytes));
    }
  }

  @override
  Future<void> finish() async => abort();

  @override
  void abort() {
    if (isClosed) return;
    isClosed = true;
    unawaited(_input.close());
    if (!_other._input.isClosed) unawaited(_other._input.close());
  }
}

/// WebRTC in memory. Opens once both sides know description and address of the
/// other one.
class WorldRtc implements RtcConnection {
  WorldRtc(this._world, this.device, this._events, this._id);

  final World _world;
  final WorldDevice device;
  final RtcEvents _events;
  final String _id;
  WorldRtc? _other;
  bool _hasCandidate = false;
  bool hasOffered = false;
  bool isOpen = false;
  bool isClosed = false;

  void _describe(String sdp) => _other = _world.rtcs[sdp];

  void _found() => scheduleMicrotask(
    () => _events.onCandidate(Candidate('of $_id', mid: '0', line: 0)),
  );

  @override
  Future<String> createOffer() async {
    hasOffered = true;
    _found();
    return _id;
  }

  @override
  Future<String> acceptOffer(String sdp) async {
    _describe(sdp);
    _found();
    return _id;
  }

  @override
  Future<void> acceptAnswer(String sdp) async => _describe(sdp);

  @override
  Future<void> addCandidate(Candidate candidate) async {
    if (_other == null || candidate.candidate != 'of ${_other!._id}') {
      throw StateError('Candidate before description or from elsewhere');
    }
    _hasCandidate = true;
    final other = _other!;
    if (!other._hasCandidate || !_world.isRtcPossible) return;
    for (final side in [this, other]) {
      side.isOpen = true;
      scheduleMicrotask(side._events.onOpen);
    }
  }

  @override
  Future<void> send(Uint8List bytes) async {
    final other = _other;
    if (isClosed || other == null) throw StateError('closed');
    if (_world.isCut || device.isCut || other.device.isCut) return;
    if (_world.losesGoodbyes && utf8.decode(bytes).contains('bye')) return;
    scheduleMicrotask(() {
      if (!other.isClosed) other._events.onMessage(bytes);
    });
  }

  /// Ends the connection as if the network had broken it.
  void fail() => _events.onClosed();

  @override
  Future<void> close() async {
    isClosed = true;
    isOpen = false;
  }
}

/// A complete device: real checks and connections, simulated network.
class WorldDevice {
  WorldDevice(this._world, this.deviceId, this.address);

  final World _world;
  final String deviceId;
  final String address;
  late final DeviceIdentity identity;
  final service = FakeDiscoveryService();
  final port = FakePortListener();
  int dials = 0;

  /// Lost its network without telling anybody.
  bool isCut = false;
  late final DiscoveryController controller = DiscoveryController(
    own: txt(deviceId: deviceId),
    service: service,
    portListener: port,
    dial: _dial,
    verify: (connection, checkDevice, isManual) => HandshakeVerification(
      connection,
      Handshake(
        identity: identity,
        issuers: _world.issuers,
        checkDevice: checkDevice,
        isManual: isManual,
      ),
    ),
    createRtc: (events) async {
      final id = 'rtc${_world.rtcs.length}';
      return _world.rtcs[id] = WorldRtc(_world, this, events, id);
    },
    hasLocalNetwork: () async => true,
    now: () => _world.now,
  );

  WorldDevice get other => _world.devices.firstWhere((d) => d != this);

  PendingConnection _dial(String address, int port) {
    dials++;
    final dial = FakeDial(address, port);
    final target = _world.devices.firstWhere((d) => d.address == address);
    if (isCut || target.isCut || target.port.openPorts == 0) {
      dial.fail();
    } else {
      final (client, server) = _Pipe.pair(_world, this.address, address);
      _world.pipes.addAll([client, server]);
      dial.succeed(client);
      target.port.connect!(server);
    }
    return dial;
  }

  /// The search of the other device finds this one.
  void appear() => other.service.emit!(
    ServiceSeen(
      name: 'service $deviceId',
      attributes: txt(deviceId: deviceId).toAttributes(),
      addresses: [address],
      port: 50000,
    ),
  );

  void disappear() => other.service.emit!(ServiceLost('service $deviceId'));

  PeerState? get connection => controller.connectionOf(other.deviceId);
  bool get isConnected => connection is PeerConnected;
  DisconnectReason? get reason => switch (connection) {
    PeerDisconnected(:final reason) => reason,
    _ => null,
  };
}

/// Two devices on one network. [small] has the smaller id.
class World {
  World._(this.tester, this.issuers);

  static Future<World> create(WidgetTester tester) async {
    final keys = await TestKeys.create();
    final world = World._(tester, keys.issuers);
    for (final device in world.devices) {
      device.identity = await keys.identity(device.deviceId);
      device.controller.resume();
    }
    await world.settle();
    return world;
  }

  final WidgetTester tester;
  final Map<String, SimplePublicKey> issuers;
  late final small = WorldDevice(this, ownId, '10.0.0.1');
  late final large = WorldDevice(this, peerId, '10.0.0.2');
  late final devices = [small, large];
  final Map<String, WorldRtc> rtcs = {};
  final List<ByteConnection> pipes = [];
  DateTime now = DateTime(2026, 12, 25, 17, 42);
  bool isCut = false;
  bool isRtcPossible = true;

  /// Drops every `bye`, over TCP and in the data channel.
  bool losesGoodbyes = false;

  Iterable<WorldRtc> get openRtcs => rtcs.values.where((r) => !r.isClosed);
  bool get arePipesClosed => pipes.cast<_Pipe>().every((p) => p.isClosed);

  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
  }

  /// Passes [time] in steps, so that messages arrive in between.
  Future<void> pass(Duration time) async {
    const step = Duration(milliseconds: 500);
    for (var t = Duration.zero; t < time; t += step) {
      now = now.add(step);
      await tester.pump(step);
      await settle();
    }
  }

  Future<void> appear() async {
    for (final device in devices) {
      device.appear();
    }
    await settle();
  }

  /// Both devices are connected and nothing superfluous is open.
  void expectConnected() {
    expect(small.isConnected, isTrue, reason: small.controller.logText);
    expect(large.isConnected, isTrue, reason: large.controller.logText);
    expect(openRtcs.where((r) => r.isOpen), hasLength(2));
    expect(openRtcs, hasLength(2));
    expect(arePipesClosed, isTrue);
  }

  /// Ends the test and checks that nothing is left open.
  Future<void> dispose() async {
    for (final device in devices) {
      device.controller.dispose();
    }
    await settle();
    await tester.pump(const Duration(seconds: 3));
    expect(openRtcs, isEmpty);
    expect(arePipesClosed, isTrue);
  }
}
