import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/signaling/tcp_listener.dart';

/// Server socket without any network.
class _FakeServerSocket extends Stream<Socket> implements ServerSocket {
  _FakeServerSocket(this.port);

  @override
  final int port;

  @override
  StreamSubscription<Socket> listen(
    void Function(Socket event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => const Stream<Socket>.empty().listen(onData);

  @override
  Future<ServerSocket> close() async => this;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late List<int> requested;
  late Set<int> occupied;
  late List<String> notices;
  late TcpPortListener listener;

  setUp(() {
    requested = [];
    occupied = {};
    notices = [];
    var nextPort = 50000;
    listener = TcpPortListener(
      bind: (port) async {
        requested.add(port);
        if (occupied.contains(port)) throw const SocketException('in use');
        return _FakeServerSocket(port == 0 ? nextPort++ : port);
      },
    );
  });

  Future<int> open() =>
      listener.open(onConnection: (_) {}, onNotice: notices.add);

  test('the system chooses the first port, reopening reuses it', () async {
    expect(await open(), 50000);
    await listener.close();
    expect(await open(), 50000);
    expect(requested, [0, 50000]);
    expect(notices, isEmpty);
  });

  test('an occupied port is replaced, the new one is kept', () async {
    await open();
    await listener.close();
    occupied.add(50000);
    expect(await open(), 50001);
    expect(notices.single, contains('50000 ist belegt'));
    await listener.close();
    expect(await open(), 50001);
    expect(requested, [0, 50000, 0, 50001]);
  });

  test('opening twice without closing is an error', () async {
    await open();
    await expectLater(open(), throwsStateError);
  });
}
