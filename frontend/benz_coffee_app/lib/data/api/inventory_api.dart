
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'api_config.dart';
import 'api_client.dart';

class ApiException implements Exception {
  final String message;

  ApiException(this.message);

  @override
  String toString() => message;
}

class InventoryApi {
  static String get _base => '${ApiConfig.baseUrl}/api/ingredients';

  static Future<List<Ingredient>> fetchAll() async {
    final res = await _send(
      () => ApiClient.get(Uri.parse('$_base/')),
    );

    return (jsonDecode(res.body) as List)
        .map((j) => Ingredient.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  static Future<Ingredient> create(Ingredient i) async {
    final res = await _send(
      () => ApiClient.post(
        Uri.parse('$_base/'),
        body: jsonEncode(_body(i)),
      ),
    );

    return Ingredient.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  static Future<Ingredient> update(Ingredient i) async {
    final res = await _send(
      () => ApiClient.patch(
        Uri.parse('$_base/${i.id}/'),
        body: jsonEncode(_body(i)),
      ),
    );

    return Ingredient.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  static Future<void> delete(String id) async {
    await _send(
      () => ApiClient.delete(Uri.parse('$_base/$id/')),
    );
  }

  static Map<String, dynamic> _body(Ingredient i) => {
        'ingredient': i.name,
        'stock': i.currentStock,
        'unit': i.unit,
        'threshold': i.reorderThreshold,
        'threshold_unit': i.reorderUnit,
        'category': i.category,
      };

  static Future<http.Response> _send(
    Future<http.Response> Function() call,
  ) async {
    http.Response res;

    try {
      res = await call().timeout(
        const Duration(seconds: 10),
      );
    } on UnauthorizedException {
      rethrow;
    } catch (_) {
      throw ApiException(
        'Cannot reach the server at ${ApiConfig.baseUrl}. Is Django running?',
      );
    }

    if (res.statusCode >= 400) {
      throw ApiException(_errorText(res));
    }

    return res;
  }

  static String _errorText(http.Response res) {
    try {
      final body = jsonDecode(res.body);

      if (body is Map) {
        if (body['message'] != null) {
          return body['message'].toString();
        }

        if (body['detail'] != null) {
          return body['detail'].toString();
        }

        return body.entries
            .map((e) =>
                '${e.key}: ${e.value is List ? (e.value as List).join(' ') : e.value}')
            .join('\n');
      }
    } catch (_) {}

    return 'Server error (${res.statusCode}).';
  }
}
