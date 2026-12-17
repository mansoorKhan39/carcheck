import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Error from our server (or from the network). `code` is the server's error code, e.g. QUOTA_EXCEEDED.
class ApiException implements Exception {
  ApiException(this.status, this.code, [this.message]);

  final int status;
  final String code;
  final String? message;

  @override
  String toString() => 'ApiException($status, $code)';
}

class ApiClient {
  ApiClient({required this.baseUrl, http.Client? client}) : _http = client ?? http.Client();

  final String baseUrl;
  final http.Client _http;
  String? token;

  /// Called when the server says 401 (session ended). NFR-10: the app goes back to login.
  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> get(String path) => _send('GET', path);

  Future<Map<String, dynamic>> post(String path, {Object? body, Duration? timeout, bool authRoute = false}) =>
      _send('POST', path, body: body, timeout: timeout, authRoute: authRoute);

  Future<Map<String, dynamic>> patch(String path, {Object? body}) => _send('PATCH', path, body: body);

  Future<Map<String, dynamic>> delete(String path, {Object? body, bool authRoute = false}) =>
      _send('DELETE', path, body: body, authRoute: authRoute);

  /// authRoute = true means a 401 is an answer ("wrong password"), not "your session ended".
  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Duration? timeout,
    bool authRoute = false,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final encoded = body == null ? null : jsonEncode(body);

    http.Response res;
    try {
      res = await _request(method, uri, headers, encoded).timeout(timeout ?? const Duration(seconds: 30));
    } on TimeoutException {
      throw ApiException(0, 'TIMEOUT');
    } on http.ClientException {
      throw ApiException(0, 'NETWORK');
    }

    var data = <String, dynamic>{};
    if (res.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {
        // not JSON (for example an HTML error page): keep data empty
      }
    }
    if (res.statusCode == 401 && !authRoute) onUnauthorized?.call();
    if (res.statusCode >= 400) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'SERVER_ERROR').toString(),
        data['message']?.toString(),
      );
    }
    return data;
  }

  Future<http.Response> _request(String method, Uri uri, Map<String, String> headers, String? body) async {
    final req = http.Request(method, uri)..headers.addAll(headers);
    if (body != null) req.body = body;
    final streamed = await _http.send(req);
    return http.Response.fromStream(streamed);
  }
}
