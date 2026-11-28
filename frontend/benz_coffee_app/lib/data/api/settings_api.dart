import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'api_client.dart';
import 'api_config.dart';
import 'inventory_api.dart' show ApiException;

class AuthApiException implements Exception {
  final String message;
  final bool locked;
  final int? attemptsRemaining;
  final int? secondsRemaining;

  AuthApiException(
    this.message, {
    this.locked = false,
    this.attemptsRemaining,
    this.secondsRemaining,
  });

  @override
  String toString() => message;
}

class SettingsApi {
  static Uri get _uri => Uri.parse('${ApiConfig.baseUrl}/api/settings/');

  // --- App Settings (from main) ---

  static Future<AppSettings> fetch() async {
    final res = await ApiClient.get(_uri).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw ApiException('Failed to load settings (${res.statusCode}).');
    }
    return _parse(res.body);
  }

  static Future<AppSettings> save({
    required bool autoArchiveOldRecipes,
  }) async {
    final res = await ApiClient.patch(
      _uri,
      body: jsonEncode({
        'autoArchiveOldRecipes': autoArchiveOldRecipes,
      }),
    ).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw ApiException('Failed to save settings (${res.statusCode}).');
    }
    return _parse(res.body);
  }

  static AppSettings _parse(String body) {
    final j = jsonDecode(body) as Map<String, dynamic>;
    return AppSettings(
      autoArchiveOldRecipes: j['autoArchiveOldRecipes'] as bool,
    );
  }

  // --- Passcode & Auth (from feature/auth-integration) ---

  static Future<void> verifyPasscode(String passcode) async {
    await _post('/api/settings/verify-passcode/', {'passcode': passcode});
  }

  static Future<void> verifyRecoveryCode(String recoveryCode) async {
    await _post('/api/settings/verify-recovery/', {
      'recovery_code': recoveryCode.trim().toUpperCase(),
    });
  }

  static Future<void> resetPasscode({
    required String recoveryCode,
    required String newPasscode,
    required String confirmPasscode,
  }) async {
    await _post('/api/settings/reset-passcode/', {
      'recovery_code': recoveryCode.trim().toUpperCase(),
      'new_passcode': newPasscode,
      'confirm_passcode': confirmPasscode,
    });
  }

  static Future<void> _post(String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if (response.statusCode == 200) return;

    Map<String, dynamic> data = {};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {}

    // 423 Locked or 401 Unauthorized from _locked_response / _failed_response
    if (data['message'] != null) {
      throw AuthApiException(
        data['message'].toString(),
        locked: data['locked'] == true || response.statusCode == 423,
        attemptsRemaining: data['attemptsRemaining'] as int?,
        secondsRemaining: data['secondsRemaining'] as int?,
      );
    }

    // 400 DRF Serializer validation error
    for (final key in [
      'passcode',
      'recovery_code',
      'new_passcode',
      'confirm_passcode',
      'non_field_errors',
      'detail',
    ]) {
      final val = data[key];
      if (val is List && val.isNotEmpty) {
        throw AuthApiException(val.first.toString());
      }
      if (val is String) {
        throw AuthApiException(val);
      }
    }

    throw AuthApiException('Request failed (${response.statusCode}).');
  }
}
