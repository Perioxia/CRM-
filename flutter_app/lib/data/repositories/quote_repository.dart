import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/quote.dart';

const _quotes = '/api/quotes';
const _plans = '/api/quote-plans';
const _salesOrders = '/api/sales-orders';

final quoteRepositoryProvider = Provider<QuoteRepository>(
  (ref) => QuoteRepository(ref.watch(apiClientProvider)),
);

class QuoteRepository {
  QuoteRepository(this._api);

  final ApiClient _api;

  Future<List<T>> _items<T>(
    String path,
    Map<String, dynamic> query,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final response = await _api.get<Map<String, dynamic>>(
      path,
      queryParameters: query,
    );
    return [
      for (final row in response.data!['items'] as List)
        parse(row as Map<String, dynamic>),
    ];
  }

  /// The server returns every matching quote; it does not page.
  Future<List<Quote>> list({int? dealId, int? clientId}) => _items(_quotes, {
    'deal_id': ?dealId,
    'client_id': ?clientId,
  }, Quote.fromJson);

  Future<List<QuotePlan>> plans() =>
      _items(_plans, {'active_only': true}, QuotePlan.fromJson);

  Future<Quote> get(int id) async {
    final response = await _api.get<Map<String, dynamic>>('$_quotes/$id');
    return Quote.fromJson(response.data!);
  }

  Future<Quote> create(Map<String, dynamic> data) async {
    final response = await _api.post<Map<String, dynamic>>(_quotes, data: data);
    return Quote.fromJson(response.data!);
  }

  Future<Uint8List> pdf(int id) async {
    final response = await _api.dio.get<List<int>>(
      '$_quotes/$id/pdf',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  }

  /// Returns the public path of the new link; any older link stops working.
  Future<String> createShareLink(int id) async {
    final response = await _api.post<Map<String, dynamic>>(
      '$_quotes/$id/share',
    );
    return response.data!['url'] as String;
  }

  Future<void> revokeShareLink(int id) =>
      _api.delete<dynamic>('$_quotes/$id/share');

  Future<void> accept(int id) => _api.post<dynamic>('$_quotes/$id/accept');

  Future<void> approve(int id) => _api.post<dynamic>('$_quotes/$id/approve');

  /// Rejects the discount while it awaits approval, otherwise the quote.
  Future<void> reject(int id) => _api.post<dynamic>('$_quotes/$id/reject');

  Future<void> invoiceSalesOrder(int salesOrderId) =>
      _api.post<dynamic>('$_salesOrders/$salesOrderId/invoice');
}
