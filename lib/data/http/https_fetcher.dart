import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../../app/app_version.dart';

/// Names app, version and contact in every request (A-30).
const String userAgent =
    'FoodStorage/$appVersion '
    '(https://github.com/jankstar/food_storage_organizer)';

/// The request was cancelled by the user.
class FetchCancelledException implements Exception {
  const FetchCancelledException();
}

/// The answer cannot be used: too large, or redirected to a place that is not
/// allowed.
class FetchRefusedException implements Exception {
  const FetchRefusedException();
}

/// A complete answer.
class FetchedBody {
  const FetchedBody(this.statusCode, this.bytes);

  final int statusCode;
  final Uint8List bytes;
}

/// Loads small files over https, with limits for time and size.
class HttpsFetcher {
  const HttpsFetcher({this._createClient = HttpClient.new});

  static const _maxRedirects = 3;
  static const _redirects = {301, 302, 303, 307, 308};

  final HttpClient Function() _createClient;

  /// Besides the exceptions above, this throws a [TimeoutException] if the
  /// answer is not complete in time, a [SocketException] without a connection,
  /// and other [IOException]s.
  ///
  /// [isAllowed] is asked about redirects, which only lead to https anyway.
  Future<FetchedBody> get(
    Uri url, {
    required int maxBytes,
    required Duration timeout,
    String? accept,
    Future<void>? cancelled,
    bool Function(Uri url)? isAllowed,
  }) async {
    final client = _createClient()..userAgent = userAgent;
    final aborted = Completer<FetchedBody>();
    Exception? abortReason;
    void abort(Exception reason) {
      if (abortReason != null) return;
      abortReason = reason;
      aborted.completeError(reason);
      client.close(force: true);
    }

    final timer = Timer(timeout, () => abort(TimeoutException(null, timeout)));
    unawaited(cancelled?.then((_) => abort(const FetchCancelledException())));
    try {
      // Closing the client does not end every phase of a request at once.
      return await Future.any([
        _load(client, url, maxBytes, accept, isAllowed),
        aborted.future,
      ]);
    } catch (_) {
      // Closing the client may be reported first, as a failure of its own.
      if (abortReason case final reason?) throw reason;
      rethrow;
    } finally {
      timer.cancel();
      client.close(force: true);
    }
  }

  static Future<FetchedBody> _load(
    HttpClient client,
    Uri url,
    int maxBytes,
    String? accept,
    bool Function(Uri url)? isAllowed,
  ) async {
    var target = url;
    for (var redirects = 0; ; redirects++) {
      if (!target.isScheme('https') || target.host.isEmpty) {
        throw const FetchRefusedException();
      }
      final request = await client.getUrl(target);
      request.followRedirects = false;
      if (accept != null) {
        request.headers.set(HttpHeaders.acceptHeader, accept);
      }
      final response = await request.close();
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (!_redirects.contains(response.statusCode) || location == null) {
        return FetchedBody(
          response.statusCode,
          await _read(response, maxBytes),
        );
      }
      final next = Uri.tryParse(location);
      if (next == null || redirects == _maxRedirects) {
        throw const FetchRefusedException();
      }
      target = target.resolveUri(next);
      if (isAllowed != null && !isAllowed(target)) {
        throw const FetchRefusedException();
      }
      await _read(response, maxBytes);
    }
  }

  static Future<Uint8List> _read(HttpClientResponse response, int max) async {
    // The length is that of the compressed answer, so it only refuses early.
    if (response.contentLength > max) throw const FetchRefusedException();
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (bytes.length + chunk.length > max) {
        throw const FetchRefusedException();
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }
}
