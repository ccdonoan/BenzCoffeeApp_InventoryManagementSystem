
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';

class UnauthorizedException implements Exception {
  @override
  String toString() =>
      'This device is not connected. Please set it up again.';
}

class ApiClient {
  static const _storage = FlutterSecureStorage();

  static String? _token;

  static void Function()? onUnauthorized;

  static Future<void> loadToken() async {
    _token = await _storage.read(key: 'token');
  }

  static bool get isConnected => _token != null;

  static Future<void> disconnect() async {
    _token = null;
    await _storage.delete(key: 'token');
  }

  /// One-time device setup: exchanges the owner's username and password for a token.
  static Future<void> connect(String username, String password) async {
    http.Response res;

    try {
      res = await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/api/auth/login/'),
            body: {
              'username': username,
              'password': password,
            },
          )
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw Exception(
        'Cannot reach the server at ${ApiConfig.baseUrl}.',
      );
    }

    if (res.statusCode == 429) {
      throw Exception('Too many attempts. Wait a minute and try again.');
    }

    if (res.statusCode == 400) {
      throw Exception('Wrong username or password.');
    }

    if (res.statusCode != 200) {
      throw Exception(
        'Server error (${res.statusCode}). Is the backend up to date and migrated?',
      );
    }

    _token = (jsonDecode(res.body) as Map)['token'] as String;

    await _storage.write(
      key: 'token',
      value: _token,
    );
  }

  /// Headers automatically include the saved authentication token.
  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Token $_token',
      };

  /// Checks whether the device is still authorized.
  static Future<http.Response> _check(http.Response res) async {
    if (res.statusCode == 401) {
      final wasConnected = _token != null;

      await disconnect();

      if (wasConnected) {
        onUnauthorized?.call();
      }

      throw UnauthorizedException();
    }

    return res;
  }

  // GET
  static Future<http.Response> get(Uri u) async {
    return _check(
      await http.get(u, headers: _headers),
    );
  }

  // POST
  static Future<http.Response> post(
    Uri u, {
    Object? body,
  }) async {
    return _check(
      await http.post(u, headers: _headers, body: body),
    );
  }

  // PATCH
  static Future<http.Response> patch(
    Uri u, {
    Object? body,
  }) async {
    return _check(
      await http.patch(u, headers: _headers, body: body),
    );
  }

  // DELETE
  static Future<http.Response> delete(Uri u) async {
    return _check(
      await http.delete(u, headers: _headers),
    );
  }
}
