import 'dart:convert';
import '../models/models.dart';
import 'api_client.dart';
import 'api_config.dart';

class ConfirmOrderResult {
  final String referenceId;
  final List<ProductionRecord> records;

  ConfirmOrderResult({required this.referenceId, required this.records});
}

class ProductionApi {
  static Uri get _baseUri => Uri.parse('${ApiConfig.baseUrl}/api/production/records/');

  static String _extractError(dynamic body, String fallback) {
    if (body is Map) {
      if (body['detail'] != null) return body['detail'].toString();
      if (body['error'] != null) return body['error'].toString();
      if (body.isNotEmpty) {
        final firstVal = body.values.first;
        return firstVal is List ? firstVal.first.toString() : firstVal.toString();
      }
    }
    return fallback;
  }

  static Future<List<ProductionRecord>> fetchAll() async {
    final res = await ApiClient.get(_baseUri);
    if (res.statusCode != 200) {
      throw Exception('Failed to load production history (${res.statusCode})');
    }
    final List<dynamic> list = jsonDecode(res.body);
    return list.map((e) => ProductionRecord.fromJson(e)).toList();
  }

  static Future<ConfirmOrderResult> confirmOrder(
    List<Map<String, dynamic>> items,
  ) async {
    final res = await ApiClient.post(
      _baseUri,
      body: jsonEncode({'items': items}),
    );

    final dynamic body = jsonDecode(res.body);
    if (res.statusCode != 201 && res.statusCode != 200) {
      throw Exception(_extractError(body, 'Order confirmation failed'));
    }

    if (body is Map<String, dynamic>) {
      final list = (body['records'] ?? body['items'] ?? [body]) as List<dynamic>;
      final records = list.map((e) => ProductionRecord.fromJson(e)).toList();
      final refId = (body['reference_id'] ??
              body['order_id'] ??
              (records.isNotEmpty ? records.first.id : 'ORD-CONFIRMED'))
          .toString();
      return ConfirmOrderResult(referenceId: refId, records: records);
    }

    final records = (body as List<dynamic>)
        .map((e) => ProductionRecord.fromJson(e))
        .toList();
    return ConfirmOrderResult(
      referenceId: records.isNotEmpty ? records.first.id : 'ORD-CONFIRMED',
      records: records,
    );
  }

  static Future<ProductionRecord> updateRecord({
    required String id,
    required int newQuantity,
    required String comment,
  }) async {
    final res = await ApiClient.patch(
      Uri.parse('${ApiConfig.baseUrl}/api/production/records/$id/'),
      body: jsonEncode({
        'quantity': newQuantity,
        'comment': comment,
      }),
    );

    final dynamic body = jsonDecode(res.body);
    if (res.statusCode != 200) {
      throw Exception(_extractError(body, 'Failed to update record'));
    }

    return ProductionRecord.fromJson(body as Map<String, dynamic>);
  }
}
