import 'dart:async';
import 'dart:io';

import 'connection.dart';

/// The TCP port other devices connect to (S-13).
abstract interface class PortListener {
  /// Opens a port chosen by the system and returns its number. Opening again
  /// reuses the previous port if it is still free.
  Future<int> open({
    required void Function(ByteConnection connection) onConnection,
    required void Function(String message) onNotice,
  });

  /// Closes the port. Safe to call when it is not open.
  Future<void> close();
}

/// Listens on IPv4 and IPv6.
class TcpPortListener implements PortListener {
  TcpPortListener({this._bind = _bindDualStack});

  final Future<ServerSocket> Function(int port) _bind;
  ServerSocket? _server;

  /// Peers may not notice a new port after a fast restart, so it is kept for
  /// the lifetime of the app. 0 lets the system choose.
  int _lastPort = 0;

  /// One dual-stack socket gives both address families the same port.
  static Future<ServerSocket> _bindDualStack(int port) =>
      ServerSocket.bind(InternetAddress.anyIPv6, port, v6Only: false);

  @override
  Future<int> open({
    required void Function(ByteConnection connection) onConnection,
    required void Function(String message) onNotice,
  }) async {
    if (_server != null) throw StateError('Port is already open');
    final server = _server = await _bindPreferred(onNotice);
    _lastPort = server.port;
    server.listen((socket) {
      final SocketConnection connection;
      try {
        connection = SocketConnection(socket);
      } on SocketException {
        // The other side was gone before its address could be read.
        socket.destroy();
        return;
      }
      onConnection(connection);
    }, onError: (Object error) => onNotice('Fehler am TCP-Port: $error'));
    return server.port;
  }

  Future<ServerSocket> _bindPreferred(
    void Function(String message) onNotice,
  ) async {
    if (_lastPort == 0) return _bind(0);
    try {
      return await _bind(_lastPort);
    } on SocketException {
      onNotice('TCP-Port $_lastPort ist belegt, ein neuer wird vergeben');
      return _bind(0);
    }
  }

  @override
  Future<void> close() async {
    final server = _server;
    _server = null;
    await server?.close();
  }
}
