import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Why news couldn't be fetched.
enum FetchFailure {
  /// No connection, or the request was blocked before it got an answer
  /// (on the web, that's also what a site that forbids reading looks like).
  network,

  /// The server answered with an error.
  server,

  /// The answer wasn't what was asked for, such as a page instead of a
  /// feed.
  unreadable,
}

/// News couldn't be fetched, for [failure].
final class FetchException implements Exception {
  const FetchException(this.failure, this.message);

  final FetchFailure failure;
  final String message;

  @override
  String toString() => 'FetchException(${failure.name}): $message';
}

/// Fetches feeds and pages over HTTP.
final class NewsClient {
  NewsClient({required this._http, this.timeout = const Duration(seconds: 15)});

  final http.Client _http;
  final Duration timeout;

  /// Some publishers turn away requests that don't look like a browser's.
  /// Browsers set this themselves and won't let a page change it.
  static const _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 (KHTML, like Gecko) '
        'Chrome/140.0 Mobile Safari/537.36 NewsOnline/2.0',
    'Accept':
        'application/rss+xml, application/atom+xml, application/xml, '
        'text/xml;q=0.9, text/html;q=0.8, */*;q=0.5',
  };

  /// The text at [uri], read as UTF-8. Throws a [FetchException].
  Future<String> getText(Uri uri) async {
    final http.Response response;
    try {
      response = await _http
          .get(uri, headers: kIsWeb ? null : _headers)
          .timeout(timeout);
    } on TimeoutException {
      throw FetchException(FetchFailure.network, 'No answer from ${uri.host}');
    } on http.ClientException catch (error) {
      throw FetchException(FetchFailure.network, error.message);
    } on Exception catch (error) {
      // dart:io's SocketException and HandshakeException, among others.
      throw FetchException(FetchFailure.network, '$error');
    }
    if (response.statusCode != 200) {
      throw FetchException(
        FetchFailure.server,
        '${uri.host} answered ${response.statusCode}',
      );
    }
    // Feeds say they are UTF-8 far more often than their headers do.
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  void close() => _http.close();
}
