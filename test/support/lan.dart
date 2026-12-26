import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/app/app.dart';
import 'package:food_storage_organizer/app/app_services.dart';
import 'package:food_storage_organizer/app/household_controller.dart';
import 'package:food_storage_organizer/app/start.dart';
import 'package:food_storage_organizer/data/repositories/household.dart';
import 'package:food_storage_organizer/network/discovery/discovery_controller.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';
import 'package:food_storage_organizer/network/discovery/peer.dart';
import 'package:food_storage_organizer/network/discovery/service_txt.dart';
import 'package:food_storage_organizer/network/pairing/invitation.dart';
import 'package:food_storage_organizer/network/pairing/pairing_inviter.dart';
import 'package:food_storage_organizer/network/signaling/connection.dart';
import 'package:food_storage_organizer/network/signaling/peer_connector.dart';
import 'package:food_storage_organizer/network/signaling/tcp_listener.dart';

import 'fake_services.dart';
import 'fakes.dart';
import 'memory_key_store.dart';

/// Waits in real time until [condition] is true.
Future<void> until(bool Function() condition, [String what = '']) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > const Duration(seconds: 15)) fail('Timeout: $what');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// A local network in memory for complete apps.
class Lan {
  final List<LanDevice> devices = [];
  final Map<LanDevice, ServiceSeen> _services = {};
  final Map<LanDevice, void Function(DiscoveryEvent event)> _searches = {};
  final Map<int, void Function(ByteConnection connection)> _ports = {};
  int _nextPort = 50000;

  /// Everything sent, as (sending side dialed, bytes).
  final List<(bool, Uint8List)> traffic = [];

  /// Whether a message gets lost, together with its connection.
  bool Function(bool isFromDialer, Uint8List bytes) isLost = (_, _) => false;

  Future<LanDevice> add({
    PeerPlatform platform = PeerPlatform.ios,
    MemoryKeyStore? keys,
    File? copyOf,
  }) async {
    final folder = Directory.systemTemp.createTempSync('fso_lan');
    final device = LanDevice._(
      this,
      folder,
      platform,
      keys ?? MemoryKeyStore(),
    );
    copyOf?.copySync(device.file.path);
    devices.add(device);
    addTearDown(() async {
      await device.stop();
      await Process.run('chmod', ['755', folder.path]);
      folder.deleteSync(recursive: true);
    });
    await device.start();
    return device;
  }

  Iterable<LanDevice> get announcing => _services.keys;
  Iterable<LanDevice> get searching => _searches.keys;
}

class LanDevice {
  LanDevice._(this._lan, this.folder, this.platform, this.keys);

  final Lan _lan;
  final Directory folder;
  final PeerPlatform platform;
  final MemoryKeyStore keys;
  late QueryExecutor _executor;
  late FoodStorageApp app;
  bool _isRunning = false;
  final FakeCameras cameras = FakeCameras();

  File get file => File('${folder.path}/food_storage.sqlite');
  HouseholdController get household => app.household;
  String get id => household.deviceId;
  PairingInviter get inviter => household.inviter!;
  Future<HouseholdOverview> get overview => household.repository.overview();
  LinkState linkTo(LanDevice other) => household.discovery!.linkOf(other.id);

  List<File> get backups => [
    for (final entry in folder.listSync())
      if (entry is File && entry.path.contains('.backup-')) entry,
  ];

  Future<void> start() async {
    _executor = NativeDatabase(file);
    app = await createApp(
      executor: _executor,
      keys: keys,
      network: HouseholdNetwork(
        createSearch: () => _LanSearch(this),
        dial: _dial,
        createDiscovery: (own, verify, connectMode) => DiscoveryController(
          own: own,
          service: _LanSearch(this),
          portListener: _LanPort(this),
          dial: _dial,
          verify: verify,
          createRtc: (events) async => FakeRtc(events),
          hasLocalNetwork: () async => true,
          connectMode: connectMode,
        ),
      ),
      platform: platform,
      services: AppServices(
        lookup: FakeLookup(),
        images: FakeImages(),
        createCamera: cameras.create,
        openLink: (_) async => false,
      ),
    ) as FoodStorageApp;
    household.resume();
    _isRunning = true;
  }

  Future<void> stop() async {
    if (!_isRunning) return;
    _isRunning = false;
    household.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    _lan._services.remove(this);
    _lan._searches.remove(this);
    await _executor.close();
  }

  /// Whether the folder accepts new files.
  Future<void> setWritable(bool value) =>
      Process.run('chmod', [value ? '755' : '555', folder.path]);

  Future<List<Map<String, Object?>>> select(String sql) =>
      _executor.runSelect(sql, const []);

  /// All rows of all tables.
  Future<Map<String, Object?>> dump() async => {
    for (final table in await select(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name NOT LIKE 'sqlite_%' ORDER BY name",
    ))
      table['name']! as String: await select(
        'SELECT * FROM "${table['name']}" ORDER BY 1, 2',
      ),
  };

  Future<void> create([String memberName = 'Anna', String? deviceName]) =>
      household.create(
        memberName: memberName,
        deviceName: deviceName ?? platform.label,
      );

  /// A new invitation, transferred as text.
  Future<Invitation> invite() async {
    await inviter.invite();
    return Invitation.tryParse(inviter.invitation!.encode())!;
  }

  Future<void> join(
    Invitation invitation, {
    String name = 'Gerät',
    bool startEmpty = false,
  }) => household.join(invitation, deviceName: name, startEmpty: startEmpty);

  /// Waits until joining has ended, with or without success.
  Future<Object?> joined() async {
    await until(
      () => household.discovery != null || household.joinState is JoinFailed,
      'joining',
    );
    return household.joinState;
  }

  PendingConnection _dial(String address, int port) =>
      _LanDial(_lan, address, port);
}

/// The complete way of [guest] into the household of [host].
Future<void> pair(
  LanDevice host,
  LanDevice guest, {
  DeviceOwner? owner,
  String name = 'Gerät',
  bool startEmpty = false,
}) async {
  await guest.join(await host.invite(), name: name, startEmpty: startEmpty);
  await until(() => host.inviter.request != null, 'request');
  await host.inviter.accept(
    owner ?? ExistingMember((await host.overview).ownMember!.id),
  );
  expect(await guest.joined(), isNull);
}

class _LanSearch implements DiscoveryService {
  _LanSearch(this._device);

  final LanDevice _device;
  Lan get _lan => _device._lan;

  @override
  Future<void> start({
    required ServiceTxt? own,
    required int port,
    required void Function(DiscoveryEvent event) onEvent,
  }) async {
    if (_lan._searches.containsKey(_device)) fail('Two searches');
    _lan._searches[_device] = onEvent;
    onEvent(const SearchStarted());
    if (own != null) {
      final service = _lan._services[_device] = ServiceSeen(
        name: own.serviceName,
        attributes: own.toAttributes(),
        addresses: const ['192.168.1.20'],
        port: port,
      );
      for (final search in [..._lan._searches.entries]) {
        if (search.key != _device) search.value(service);
      }
    }
    for (final service in [..._lan._services.entries]) {
      if (service.key != _device) onEvent(service.value);
    }
  }

  @override
  Future<void> stop() async {
    _lan._searches.remove(_device);
    final service = _lan._services.remove(_device);
    if (service == null) return;
    for (final search in [..._lan._searches.values]) {
      search(ServiceLost(service.name));
    }
  }

  @override
  Future<void> resolveAgain(String serviceName) async {}
}

class _LanPort implements PortListener {
  _LanPort(this._device);

  final LanDevice _device;
  int? _port;

  @override
  Future<int> open({
    required void Function(ByteConnection connection) onConnection,
    required void Function(String message) onNotice,
  }) async {
    final port = _port = _device._lan._nextPort++;
    _device._lan._ports[port] = onConnection;
    return port;
  }

  @override
  Future<void> close() async => _device._lan._ports.remove(_port);
}

class _LanDial implements PendingConnection {
  _LanDial(this._lan, this._address, this._port);

  final Lan _lan;
  final String _address;
  final int _port;

  @override
  late final Future<ByteConnection> connection = () async {
    final accept = _lan._ports[_port];
    if (accept == null) throw const SocketException('refused');
    final client = _LanPipe(_lan, _address, isDialer: true);
    final server = _LanPipe(_lan, '192.168.1.99', isDialer: false);
    client._other = server;
    server._other = client;
    accept(server);
    return client;
  }();

  @override
  void cancel() {}
}

class _LanPipe implements ByteConnection {
  _LanPipe(this._lan, this.remoteAddress, {required this.isDialer});

  final Lan _lan;
  final bool isDialer;
  @override
  final String remoteAddress;
  late final _LanPipe _other;
  final StreamController<Uint8List> _input = StreamController();
  bool _isClosed = false;

  @override
  Stream<Uint8List> get input => _input.stream;

  @override
  void send(List<int> bytes) {
    if (_isClosed || _other._input.isClosed) return;
    final copy = Uint8List.fromList(bytes);
    _lan.traffic.add((isDialer, copy));
    if (_lan.isLost(isDialer, copy)) return abort();
    // In two parts, as TCP may deliver it.
    final half = copy.length ~/ 2;
    _other._input
      ..add(Uint8List.sublistView(copy, 0, half))
      ..add(Uint8List.sublistView(copy, half));
  }

  @override
  Future<void> finish() async => abort();

  @override
  void abort() {
    if (_isClosed) return;
    _isClosed = true;
    unawaited(_input.close());
    if (!_other._input.isClosed) unawaited(_other._input.close());
  }
}

/// Whether [bytes] are a message of [type].
bool isMessage(Uint8List bytes, String type) =>
    utf8.decode(bytes, allowMalformed: true).contains('"type":"$type"');
