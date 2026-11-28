import 'dart:convert';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'inventory_api.dart';
import 'api_client.dart';

class DashboardApi {
  static String get _baseUrl => '${ApiConfig.baseUrl}/api/dashboard/';

  static Future<Map<String, dynamic>> fetchDashboardData() async {
    http.Response res;

    try {
      res = await ApiClient.get(Uri.parse(_baseUrl))
          .timeout(const Duration(seconds: 10));
    } on UnauthorizedException {
      rethrow;
    } catch (_) {
      throw ApiException('Cannot reach server for dashboard data.');
    }

    if (res.statusCode == 200) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }

    throw ApiException(
      'Failed to load dashboard (${res.statusCode}).',
    );
  }
}
