import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Fetches public pages politely: one request at a time, a pause between
/// requests to the same host, a clear user agent and a timeout.
abstract class Fetcher {
  Future<String> get(Uri url);
}

class HttpFetcher implements Fetcher {
  HttpFetcher({
    http.Client? client,
    this.pause = const Duration(milliseconds: 1500),
    this.timeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client();

  static const userAgent =
      'Mozilla/5.0 (compatible; SanDealCaPhe/0.1; personal deal tracker)';

  final http.Client _client;
  final Duration pause;
  final Duration timeout;
  final _lastHit = <String, DateTime>{};

  @override
  Future<String> get(Uri url) async {
    final last = _lastHit[url.host];
    if (last != null) {
      final wait = pause - DateTime.now().difference(last);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
    }
    _lastHit[url.host] = DateTime.now();
    final res = await _client.get(url, headers: {
      'User-Agent': userAgent,
      'Accept-Language': 'vi-VN,vi;q=0.9',
    }).timeout(timeout);
    if (res.statusCode != 200) {
      throw FetchException(url, res.statusCode);
    }
    return utf8.decode(res.bodyBytes, allowMalformed: true);
  }

  void close() => _client.close();
}

class FetchException implements Exception {
  FetchException(this.url, this.status);
  final Uri url;
  final int status;
  @override
  String toString() => 'HTTP $status for $url';
}
