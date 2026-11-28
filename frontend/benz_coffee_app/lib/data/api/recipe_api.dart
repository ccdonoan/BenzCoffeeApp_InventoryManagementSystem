
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'api_config.dart';
import 'inventory_api.dart'; // ApiException
import 'api_client.dart';
import 'package:flutter/foundation.dart';

class RecipeApi {
  static String get _base => '${ApiConfig.baseUrl}/api/recipes';

  static Future<List<Recipe>> fetchAll() async {
    final res = await _send(
      () => ApiClient.get(Uri.parse('$_base/')),
    );

    return (_decode(res) as List)
        .map((j) => Recipe.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  static Future<Recipe> create(Recipe r) async {
    final res = await _send(
      () => ApiClient.post(
        Uri.parse('$_base/'),
        body: jsonEncode(_body(r)),
      ),
    );

    return Recipe.fromJson(
      _decode(res) as Map<String, dynamic>,
    );
  }

  static Future<Recipe> update(Recipe r) async {
    final res = await _send(
      () => ApiClient.patch(
        Uri.parse('$_base/${r.id}/'),
        body: jsonEncode(_body(r)),
      ),
    );

    return Recipe.fromJson(
      _decode(res) as Map<String, dynamic>,
    );
  }

  static Future<Recipe> setArchived(String id, bool archived) async {
    final res = await _send(
      () => ApiClient.patch(
        Uri.parse('$_base/$id/'),
        body: jsonEncode({'isArchived': archived}),
      ),
    );

    return Recipe.fromJson(
      _decode(res) as Map<String, dynamic>,
    );
  }

  static Future<void> delete(String id) async {
    await _send(
      () => ApiClient.delete(Uri.parse('$_base/$id/')),
    );
  }

  static Map<String, dynamic> _body(Recipe r) => {
        'name': r.name,
        'category': r.category,
        'subcategory': r.subcategory,
        'price': r.price,
        'yieldAmount': r.yieldAmount,
        'yieldUnit': r.yieldUnit,
        'description': r.description,
        'isArchived': r.isArchived,
        'imageUrl': r.imageUrl,
        'ingredients': r.ingredients
            .map((i) => {
                  'ingredientId': int.parse(i.ingredientId),
                  'quantity': i.quantity,
                  'unit': i.unit,
                })
            .toList(),
      };

  static dynamic _decode(http.Response res) =>
      jsonDecode(utf8.decode(res.bodyBytes));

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
    } catch (e) {
      debugPrint('HTTP REQUEST ERROR: $e');

      throw ApiException(
        'Request failed: $e',
      );
    }

    debugPrint('API STATUS: ${res.statusCode}');
    debugPrint('API RESPONSE: ${res.body}');

    if (res.statusCode >= 400) {
      throw ApiException(_errorText(res));
    }

    return res;
  }

  static String _errorText(http.Response res) {
    try {
      final body = _decode(res);

      if (body is Map) {
        if (body['message'] != null) {
          return body['message'].toString();
        }

        if (body['detail'] != null) {
          return body['detail'].toString();
        }

        return body.entries
            .map((e) => '${e.key}: ${_flat(e.value)}')
            .join('\n');
      }
    } catch (_) {}

    return 'Server error (${res.statusCode}).';
  }

  static String _flat(dynamic v) {
    if (v is List) {
      return v.map(_flat).where((s) => s.isNotEmpty).join(', ');
    }

    if (v is Map) {
      return v.entries
          .map((e) => '${e.key}: ${_flat(e.value)}')
          .join(', ');
    }

    return '$v';
  }
}
