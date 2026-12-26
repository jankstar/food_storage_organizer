import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app.dart';
import 'package:food_storage_organizer/app/app_services.dart';
import 'package:food_storage_organizer/app/household_controller.dart';
import 'package:food_storage_organizer/core/app_language.dart';
import 'package:food_storage_organizer/data/db/change_log.dart';
import 'package:food_storage_organizer/data/db/database_backup.dart';
import 'package:food_storage_organizer/data/repositories/household.dart';
import 'package:food_storage_organizer/data/repositories/household_repository.dart';
import 'package:food_storage_organizer/data/repositories/product_repository.dart';
import 'package:food_storage_organizer/data/repositories/product_usage.dart';
import 'package:food_storage_organizer/data/repositories/settings_repository.dart';
import 'package:food_storage_organizer/data/repositories/shopping_repository.dart';
import 'package:food_storage_organizer/data/repositories/storage_location_repository.dart';
import 'package:food_storage_organizer/network/discovery/discovery_controller.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';
import 'package:food_storage_organizer/network/signaling/connect_policy.dart';
import 'package:food_storage_organizer/network/signaling/connection.dart';
import 'package:food_storage_organizer/network/signaling/handshake.dart';
import 'package:food_storage_organizer/network/signaling/handshake_result.dart';
import 'package:food_storage_organizer/network/signaling/membership.dart';
import 'package:food_storage_organizer/network/signaling/signaling_channel.dart';
import 'package:food_storage_organizer/network/signaling/signaling_message.dart';
import 'package:food_storage_organizer/network/signaling/signed_text.dart';
import 'package:food_storage_organizer/network/signaling/tcp_listener.dart';
import 'package:food_storage_organizer/network/signaling/verification.dart';
import 'package:food_storage_organizer/network/transport/rtc_connection.dart';

import 'databases.dart';
import 'fake_services.dart';
import 'product_usage.dart';

const ownId = '11111111-0000-4000-8000-000000000001';
const peerId = '3f2a0000-0000-4000-8000-000000000002';

/// Smaller than [ownId], so that device has to connect first.
const smallerId = '0a0a0000-0000-4000-8000-000000000004';
final household = householdHashOf('household');

ServiceTxt txt({
  String deviceId = peerId,
  String? householdHash,
  int version = protocolVersion,
  PeerPlatform platform = PeerPlatform.ios,
}) => ServiceTxt(
  version: version,
  householdHash: householdHash ?? household,
  deviceId: deviceId,
  platform: platform,
);

final ownTxt = txt(deviceId: ownId, platform: PeerPlatform.macos);

ServiceSeen seen(ServiceTxt txt, {bool resolved = true}) => ServiceSeen(
  name: txt.serviceName,
  attributes: txt.toAttributes(),
  addresses: resolved ? const ['192.168.1.20', 'fe80::1'] : const [],
  port: resolved ? 50123 : 0,
);

/// Simulated search. Counts running services to detect duplicates.
class FakeDiscoveryService implements DiscoveryService {
  int starts = 0;
  int stops = 0;
  int running = 0;
  int maxRunning = 0;
  final List<ServiceTxt> announced = [];
  void Function(DiscoveryEvent event)? emit;

  /// Holds back start and stop to simulate a slow platform.
  Duration delay = Duration.zero;
  Object? startError;
  final List<String> resolvedAgain = [];

  @override
  Future<void> resolveAgain(String serviceName) async =>
      resolvedAgain.add(serviceName);

  @override
  Future<void> start({
    required ServiceTxt? own,
    required int port,
    required void Function(DiscoveryEvent event) onEvent,
  }) async {
    starts++;
    running++;
    if (running > maxRunning) maxRunning = running;
    if (own != null) announced.add(own);
    emit = onEvent;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (startError case final error?) throw error;
  }

  @override
  Future<void> stop() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (running > 0) {
      running--;
      stops++;
    }
  }
}

class FakePortListener implements PortListener {
  int openPorts = 0;
  int maxOpenPorts = 0;

  void Function(ByteConnection connection)? connect;

  @override
  Future<int> open({
    required void Function(ByteConnection connection) onConnection,
    required void Function(String message) onNotice,
  }) async {
    connect = onConnection;
    openPorts++;
    if (openPorts > maxOpenPorts) maxOpenPorts = openPorts;
    return 50000;
  }

  @override
  Future<void> close() async => openPorts = 0;
}

/// Connection without content, for tests that script the check itself.
class FakeConnection implements ByteConnection {
  FakeConnection([this.remoteAddress = '192.168.1.99']);

  @override
  final String remoteAddress;
  bool isClosed = false;

  @override
  Stream<Uint8List> get input => const Stream.empty();

  @override
  void send(List<int> bytes) {}

  @override
  Future<void> finish() async => isClosed = true;

  @override
  void abort() => isClosed = true;
}

class FakeDial implements PendingConnection {
  FakeDial(this.address, this.port);

  final String address;
  final int port;
  final Completer<ByteConnection> _completer = Completer();
  bool isCancelled = false;

  void succeed([ByteConnection? connection]) =>
      _completer.complete(connection ?? FakeConnection(address));

  void fail() => _completer.completeError(Exception('refused'));

  @override
  Future<ByteConnection> get connection => _completer.future;

  @override
  void cancel() {
    isCancelled = true;
    if (!_completer.isCompleted) fail();
  }
}

/// Signaling channel whose messages the test sends and reads.
class FakeChannel implements SignalingChannel {
  final List<SignalingMessage> sent = [];
  bool isFinished = false;
  bool isAborted = false;
  void Function(SignalingMessage message)? _onMessage;
  void Function(HandshakeResult reason)? _onClosed;

  bool get isClosed => isFinished || isAborted;

  @override
  String get remoteAddress => '192.168.1.99';

  @override
  void listen({
    required void Function(SignalingMessage message) onMessage,
    required void Function(HandshakeResult reason) onClosed,
  }) {
    _onMessage = onMessage;
    _onClosed = onClosed;
  }

  void receive(SignalingMessage message) => _onMessage!(message);

  void closeByPeer([HandshakeResult reason = const Unfinished('x')]) =>
      _onClosed!(reason);

  @override
  void send(SignalingMessage message) {
    if (!isClosed) sent.add(message);
  }

  @override
  Future<void> finish() async => isFinished = true;

  @override
  void abort() => isAborted = true;
}

/// WebRTC connection whose events the test triggers.
class FakeRtc implements RtcConnection {
  FakeRtc(this.events);

  final RtcEvents events;
  final List<String> calls = [];
  final List<Uint8List> sent = [];
  bool isClosed = false;
  Object? sendError;

  /// Holds back creating descriptions.
  Completer<void>? gate;

  @override
  Future<String> createOffer() async {
    calls.add('createOffer');
    await gate?.future;
    return 'own offer';
  }

  @override
  Future<String> acceptOffer(String sdp) async {
    calls.add('acceptOffer $sdp');
    await gate?.future;
    return 'own answer';
  }

  @override
  Future<void> acceptAnswer(String sdp) async {
    calls.add('acceptAnswer $sdp');
    await gate?.future;
  }

  @override
  Future<void> addCandidate(Candidate candidate) async {
    calls.add('addCandidate ${candidate.candidate}');
    if (candidate.candidate == 'bad') throw Exception('bad candidate');
  }

  @override
  Future<void> send(Uint8List bytes) async {
    if (sendError case final error?) throw error;
    sent.add(bytes);
  }

  @override
  Future<void> close() async => isClosed = true;
}

class FakeVerification implements Verification {
  FakeVerification(this.connection, this.checkDevice);

  final ByteConnection connection;
  final DeviceCheck Function(String deviceId) checkDevice;
  final Completer<HandshakeResult> _completer = Completer();
  bool isCancelled = false;

  @override
  final FakeChannel channel = FakeChannel();

  void complete(HandshakeResult result) => _completer.complete(result);

  @override
  Future<HandshakeResult> get result => _completer.future;

  @override
  void cancel() {
    isCancelled = true;
    connection.abort();
    if (!_completer.isCompleted) complete(const Unfinished('abgebrochen'));
  }
}

/// Records connection attempts and checks. Tests decide their outcome.
class FakeNetwork {
  final List<FakeDial> dials = [];
  final List<FakeVerification> verifications = [];
  final List<FakeRtc> connections = [];

  int get openConnections => connections.where((c) => !c.isClosed).length;

  /// Opens the data channel of the latest connection.
  void open() => connections.last.events.onOpen();

  /// Delivers a message as if the other side had sent it.
  void receive(Object? message) =>
      connections.last.events.onMessage(utf8.encode(jsonEncode(message)));

  Future<RtcConnection> createRtc(RtcEvents events) async {
    final connection = FakeRtc(events);
    connections.add(connection);
    return connection;
  }

  /// Lets every attempt fail at once.
  bool refuseAll = false;

  PendingConnection dial(String address, int port) {
    final dial = FakeDial(address, port);
    dials.add(dial);
    if (refuseAll) dial.fail();
    return dial;
  }

  Verification verify(
    ByteConnection connection,
    DeviceCheck Function(String deviceId) checkDevice,
    bool Function(String deviceId) isManual, {
    required bool isIncoming,
  }) {
    final verification = FakeVerification(connection, checkDevice);
    verifications.add(verification);
    return verification;
  }
}

final _publicKey = SimplePublicKey(
  List.filled(32, 1),
  type: KeyPairType.ed25519,
);
final _keyPair = SimpleKeyPairData(
  List.filled(32, 2),
  publicKey: _publicKey,
  type: KeyPairType.ed25519,
);

/// Not valid, because the harness scripts the check.
final _household = StoredHousehold(
  id: '7d0f4c52-6b1e-4a7e-9a35-2f8c1b6e0d94',
  founder: Founder(deviceId: ownId, publicKey: _publicKey),
  chain: [SignedText('{}', List.filled(64, 0))],
);

/// For an app without a household, which must not touch the network (S-49).
HouseholdNetwork unusedNetwork() => HouseholdNetwork(
  createSearch: () => fail('Must not search'),
  dial: (_, _) => fail('Must not connect'),
  createDiscovery: (_, _, _) => fail('Must not announce'),
);

class Harness {
  Harness({
    this.connectMode = ConnectMode.automatic,
    this.language = AppLanguage.system,
  }) {
    addTearDown(database.close);
  }

  final ConnectMode connectMode;
  final AppLanguage language;
  final database = memoryDatabase();
  late final settings = SettingsRepository(database);
  late final usage = FakeProductUsage(ShoppingProductUsage(database));
  late final log = ChangeLog(database, deviceId: ownId, now: () => now);
  late final products = ProductRepository(database, log, usage: usage);
  late final shopping = ShoppingRepository(
    database,
    log,
    products,
    now: () => now,
  );
  late final app = FoodStorageApp(
    household: householdController,
    settings: settings,
    language: language,
    shopping: shopping,
    products: products,
    locations: StorageLocationRepository(database),
    services: services,
  );
  late final households = HouseholdRepository(database, log, settings);

  /// Belongs to a household from the beginning. Its connections are those of
  /// [controller].
  late final householdController = HouseholdController(
    deviceId: ownId,
    platform: PeerPlatform.macos,
    repository: households,
    backup: DatabaseBackup(database),
    network: HouseholdNetwork(
      createSearch: () => fail('Must not search'),
      dial: network.dial,
      createDiscovery: (_, _, _) => controller,
    ),
    loadKey: () async => null,
    connectMode: connectMode,
    now: () => now,
  )..open(_keyPair, _household);
  final cameras = FakeCameras();
  final lookup = FakeLookup();
  final images = FakeImages();
  final openedLinks = <Uri>[];
  bool canOpenLinks = true;
  late final services = AppServices(
    lookup: lookup,
    images: images,
    createCamera: cameras.create,
    openLink: (url) async {
      openedLinks.add(url);
      return canOpenLinks;
    },
  );
  final network = FakeNetwork();
  final service = FakeDiscoveryService();
  final port = FakePortListener();
  DateTime now = DateTime(2026, 12, 25, 17, 42);
  bool hasNetwork = true;

  late final controller = DiscoveryController(
    own: ownTxt,
    service: service,
    portListener: port,
    dial: network.dial,
    verify: network.verify,
    createRtc: network.createRtc,
    hasLocalNetwork: () async => hasNetwork,
    connectMode: connectMode,
    now: () => now,
  );
}
