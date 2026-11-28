import 'dart:convert';

import '../models/models.dart';
import 'api_client.dart';
import 'api_config.dart';
import 'inventory_api.dart' show ApiException;

class AuditApi {
  static Future<List<AuditLogEntry>> fetchAll() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/api/audit-logs/')
        .replace(queryParameters: {'period': 'all', 'limit': '5000'});
    final res = await ApiClient.get(uri).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw ApiException('Failed to load audit log (${res.statusCode}).');
    }
    return (jsonDecode(res.body) as List)
        .map((j) => AuditLogEntry.fromJson(j as Map<String, dynamic>))
        .toList();
  }
}
