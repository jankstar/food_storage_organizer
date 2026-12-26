import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/data/http/https_fetcher.dart';

/// A server of the test on this device. Every request ends up here, no matter
/// which address it is for, so nothing reaches the internet.
class Loopback {
  Loopback._(this._server);

  final HttpServer _server;
  final List<HttpRequest> requests = [];

  /// Addresses the client wanted to connect to.
  final List<Uri> targets = [];

  static Future<Loopback> start(
    Future<void> Function(HttpRequest request) answer,
  ) async {
    final loopback = Loopback._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    addTearDown(() => loopback._server.close(force: true));
    loopback._server.listen((request) async {
      loopback.requests.add(request);
      try {
        await answer(request);
        await request.response.close();
      } on Exception {
        // The client has gone away.
      }
    });
    return loopback;
  }

  HttpsFetcher get fetcher => HttpsFetcher(
    createClient: () => HttpClient()
      ..findProxy = ((_) => 'DIRECT')
      ..connectionFactory = (url, _, _) {
        targets.add(url);
        return Socket.startConnect(InternetAddress.loopbackIPv4, _server.port);
      },
  );
}

/// Fails like a device without a connection.
HttpsFetcher offlineFetcher() => HttpsFetcher(
  createClient: () => HttpClient()
    ..findProxy = ((_) => 'DIRECT')
    ..connectionFactory = ((_, _, _) =>
        throw const SocketException('Failed host lookup')),
);
