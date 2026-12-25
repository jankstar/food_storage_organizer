import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// A byte stream to another device. Replaced by an in-memory version in tests.
abstract interface class ByteConnection {
  String get remoteAddress;

  /// Received bytes. Single subscription.
  Stream<Uint8List> get input;

  void send(List<int> bytes);

  /// Sends what is pending, then closes. Safe to call more than once.
  Future<void> finish();

  /// Closes at once.
  void abort();
}

/// An outgoing connection that is being made.
abstract interface class PendingConnection {
  Future<ByteConnection> get connection;

  /// Gives up. A connection that is made nevertheless gets closed.
  void cancel();
}

typedef Dial = PendingConnection Function(String address, int port);

/// Sorts [addresses] for connecting: IPv4 first, then IPv6. Link-local IPv6
/// addresses without an interface cannot be reached and are left out (S-26).
List<String> dialOrder(List<String> addresses) {
  final v4 = <String>[];
  final v6 = <String>[];
  for (final address in addresses) {
    final parsed = InternetAddress.tryParse(address);
    if (parsed == null) continue;
    if (parsed.type == InternetAddressType.IPv4) {
      v4.add(address);
    } else if (!parsed.isLinkLocal || address.contains('%')) {
      v6.add(address);
    }
  }
  return [...v4, ...v6];
}

/// [ByteConnection] over a TCP socket.
class SocketConnection implements ByteConnection {
  SocketConnection(this._socket)
    : remoteAddress = _readable(_socket.remoteAddress.address) {
    // Write errors also end the input, which is where they are handled.
    _socket.done.ignore();
    _subscription = _socket.listen(
      (chunk) {
        if (!_isFinishing) _input.add(chunk);
      },
      onError: (Object error) {
        if (!_isFinishing) _input.addError(error);
      },
      onDone: () {
        if (!_remoteClosed.isCompleted) _remoteClosed.complete();
        _input.close();
      },
    );
    _input
      ..onPause = _pause
      ..onResume = _resume;
  }

  /// Time the other side has to close after this side is finished.
  static const _lingerTime = Duration(seconds: 1);

  final Socket _socket;
  final StreamController<Uint8List> _input = StreamController();
  final Completer<void> _remoteClosed = Completer();
  late final StreamSubscription<Uint8List> _subscription;
  bool _isFinishing = false;

  @override
  final String remoteAddress;

  /// IPv4 addresses arrive as "::ffff:192.168.1.2" on a dual-stack socket.
  static String _readable(String address) =>
      address.startsWith('::ffff:') ? address.substring(7) : address;

  @override
  Stream<Uint8List> get input => _input.stream;

  void _pause() {
    if (!_isFinishing) _subscription.pause();
  }

  void _resume() {
    if (_subscription.isPaused) _subscription.resume();
  }

  @override
  void send(List<int> bytes) {
    if (!_isFinishing) _socket.add(bytes);
  }

  @override
  Future<void> finish() async {
    if (_isFinishing) return;
    _isFinishing = true;
    // Unread data would make the system reset the connection, and the peer
    // could lose the last message. So the rest is read and dropped.
    _resume();
    try {
      await Future.wait([_socket.close(), _remoteClosed.future])
          .timeout(_lingerTime);
    } on Exception {
      // Closed below in any case.
    }
    abort();
  }

  @override
  void abort() {
    _isFinishing = true;
    _socket.destroy();
    unawaited(_subscription.cancel());
    if (!_input.isClosed) _input.close();
  }
}

/// Connects to [address] over TCP.
PendingConnection dialSocket(String address, int port) =>
    _PendingSocket(address, port);

class _PendingSocket implements PendingConnection {
  _PendingSocket(String address, int port) {
    connection = _connect(address, port);
    // After cancel nobody may be waiting any more.
    connection.ignore();
  }

  ConnectionTask<Socket>? _task;
  bool _isCancelled = false;

  @override
  late final Future<ByteConnection> connection;

  Future<ByteConnection> _connect(String address, int port) async {
    final task = _task = await Socket.startConnect(address, port);
    if (_isCancelled) task.cancel();
    final socket = await task.socket;
    if (_isCancelled) {
      socket.destroy();
      throw const SocketException('Cancelled');
    }
    socket.setOption(SocketOption.tcpNoDelay, true);
    return SocketConnection(socket);
  }

  @override
  void cancel() {
    _isCancelled = true;
    _task?.cancel();
  }
}
