import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_ewallet/services/session.dart';
import 'package:flutter_ewallet/utils/api_config.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// Client for the E-Wallet API: attaches the access token, renews it once when
/// it runs out, and turns every failure into an [ApiException].
class HttpService {
  HttpService._();

  /// Replaced in tests.
  @visibleForTesting
  static http.Client client = http.Client();

  static const Duration _timeout = Duration(seconds: 25);

  static const Map<String, String> _jsonHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  /// One renewal at a time. The server swaps the refresh token on every use,
  /// so parallel renewals would sign the user out.
  static Future<void>? _renewal;

  static Uri _uri(String path) => Uri.parse('${ApiConfig.baseUrl}$path');

  static Future<Map<String, dynamic>> postPublic(
    String path,
    Map<String, dynamic> body,
  ) =>
      _guard(() async => _decode(await client.post(_uri(path),
          headers: _jsonHeaders, body: jsonEncode(body))));

  /// Reads as someone other than the signed-in user.
  static Future<Map<String, dynamic>> getAs(String token, String path) =>
      _guard(() async => _decode(await client.get(_uri(path),
          headers: {..._jsonHeaders, 'Authorization': 'Bearer $token'})));

  static Future<Map<String, dynamic>> get(String path) =>
      _authed((headers) => client.get(_uri(path), headers: headers));

  /// Pass the same [idempotencyKey] when retrying a payment, so the server
  /// returns the first result instead of paying twice.
  static Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    String? idempotencyKey,
  }) =>
      _authed((headers) => client.post(
            _uri(path),
            headers: {
              ...headers,
              if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
            },
            body: jsonEncode(body),
          ));

  static Future<Map<String, dynamic>> put(
    String path,
    Map<String, dynamic> body,
  ) =>
      _authed((headers) =>
          client.put(_uri(path), headers: headers, body: jsonEncode(body)));

  static Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? body,
  }) =>
      _authed((headers) => client.delete(
            _uri(path),
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          ));

  static Future<Map<String, dynamic>> upload(
    String path, {
    required List<int> bytes,
    required String filename,
    required MediaType contentType,
  }) =>
      _authed((headers) async {
        final request = http.MultipartRequest('POST', _uri(path))
          ..headers['Authorization'] = headers['Authorization'] ?? ''
          ..files.add(http.MultipartFile.fromBytes('file', bytes,
              filename: filename, contentType: contentType));
        return http.Response.fromStream(await client.send(request));
      });

  static Future<Map<String, dynamic>> _authed(
    Future<http.Response> Function(Map<String, String> headers) send,
  ) =>
      _guard(() async {
        if (Session.instance.accessTokenExpired) await _renew();
        var usedToken = Session.instance.accessToken;
        var response = await send(_headers(usedToken));

        if (response.statusCode == 401) {
          // Another request may already have renewed it while this one ran.
          if (usedToken == Session.instance.accessToken) await _renew();
          usedToken = Session.instance.accessToken;
          response = await send(_headers(usedToken));
          if (response.statusCode == 401) throw await _expire();
        }
        return _decode(response);
      });

  static Map<String, String> _headers(String? token) => {
        ..._jsonHeaders,
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static Future<void> _renew() =>
      _renewal ??= _doRenew().whenComplete(() => _renewal = null);

  static Future<void> _doRenew() async {
    final session = Session.instance;
    final before = session.accessToken;
    if (!await session.adoptSavedTokens()) throw _signedOut();
    // Another browser tab got there first.
    if (session.accessToken != before && !session.accessTokenExpired) return;
    final refreshToken = session.refreshToken!;

    final response = await client.post(
      _uri('/auth/refresh-token'),
      headers: _headers(refreshToken),
    );
    if (response.statusCode >= 500) {
      throw ApiException(_serverDown, statusCode: response.statusCode);
    }
    if (response.statusCode != 200) throw await _expire();

    final body = _decode(response);
    final data = body['data'] is Map ? body['data'] as Map : body;
    final access = data['token']?.toString() ?? '';
    if (access.isEmpty) throw await _expire();
    await session.updateTokens(
      access: access,
      refresh: data['refreshToken']?.toString(),
    );
  }

  static Future<ApiException> _expire() async {
    await Session.instance.expire();
    return _signedOut();
  }

  static ApiException _signedOut() => ApiException(
        'You\'ve been signed out. Please sign in again.',
        statusCode: 401,
      );

  /// Applies the timeout and names connection problems.
  static Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run().timeout(_timeout);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException(
        'The server is taking too long to respond. Please try again.',
        unconfirmed: true,
      );
    } catch (_) {
      throw ApiException(
        'Can\'t reach the server. Check your connection and try again.',
        unconfirmed: true,
      );
    }
  }

  static const String _serverDown =
      'The server had a problem. Please try again in a moment.';

  static Map<String, dynamic> _decode(http.Response response) {
    final status = response.statusCode;
    Map<String, dynamic> body = {};
    if (response.body.isNotEmpty) {
      try {
        // Names can hold any script, so never fall back to Latin-1.
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        body = decoded is Map<String, dynamic> ? decoded : {'data': decoded};
      } on FormatException {
        // An HTML error page from a proxy, for example.
        if (status < 400) throw ApiException(_serverDown, statusCode: status);
      }
    }
    if (status < 400) return body;

    if (status >= 500 && status != 503) {
      throw ApiException(_serverDown, statusCode: status, unconfirmed: true);
    }
    throw ApiException(
      _firstValidationError(body['errors']) ??
          body['message']?.toString() ??
          'That didn\'t work. Please try again.',
      statusCode: status,
    );
  }

  static String? _firstValidationError(dynamic errors) {
    if (errors is! List || errors.isEmpty) return null;
    final first = errors.first;
    return first is Map ? first['message']?.toString() : null;
  }
}

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.unconfirmed = false});

  /// Ready to show to the user.
  final String message;
  final int? statusCode;

  /// The request may have gone through even though no answer came back.
  final bool unconfirmed;

  @override
  String toString() => message;
}
