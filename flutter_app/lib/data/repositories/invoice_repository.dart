import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/catalog_json.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';

final invoiceRepositoryProvider = Provider<InvoiceRepository>(
  (ref) => InvoiceRepository(ref.watch(apiClientProvider)),
);

typedef AccountingState = ({String? status, String? provider});

/// Sales orders and invoices (`/api/invoices`), plus the team list.
class InvoiceRepository {
  InvoiceRepository(this._api);

  final ApiClient _api;

  Future<CatalogPage<InvoiceRow>> _list(
    String path,
    Map<String, dynamic> query,
  ) async {
    final response = await _api.get(path, queryParameters: query);
    final body = jsonObject(response.data);
    return (
      items: jsonList(body, 'items').map(InvoiceRow.fromSales).toList(),
      total: jsonField<int>(body, 'total'),
    );
  }

  Future<CatalogPage<InvoiceRow>> invoices({
    required int skip,
    required int limit,
    String? status,
    String search = '',
    int? clientId,
  }) => _list(ApiEndpoints.invoices, {
    'skip': skip,
    'limit': limit,
    'status': ?status,
    'client_id': ?clientId,
    if (search.isNotEmpty) 'search': search,
  });

  Future<CatalogPage<InvoiceRow>> teamInvoices({
    required int skip,
    required int limit,
    String? status,
  }) => _list(ApiEndpoints.managerInvoices, {
    'skip': skip,
    'limit': limit,
    'status': ?status,
  });

  Future<InvoiceDoc> invoice(int id) async {
    final response = await _api.get(ApiEndpoints.invoiceById(id));
    return InvoiceDoc.fromSales(jsonObject(response.data));
  }

  /// Returns the new invoice's id.
  Future<int> create(Map<String, dynamic> body) async {
    final response = await _api.post(ApiEndpoints.invoices, data: body);
    return jsonField<int>(jsonObject(response.data), 'id');
  }

  /// The rate a line with no product of its own is taxed at.
  Future<num> orderTaxRate() async {
    final response = await _api.get('/api/quotes/defaults');
    return jsonField<num>(jsonObject(response.data), 'tax_rate');
  }

  /// The download needs the auth header, so it goes through the API client.
  Future<Uint8List> pdf(int id) async {
    try {
      final response = await _api.dio.get<List<int>>(
        '${ApiEndpoints.invoiceById(id)}/pdf',
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data!);
    } on DioException catch (error) {
      throw ApiException.fromDioError(_readableError(error));
    }
  }

  /// Returns the public path of the new link; any older link stops working.
  Future<String> createShareLink(int id) async {
    final response = await _api.post('${ApiEndpoints.invoiceById(id)}/share');
    return jsonField<String>(jsonObject(response.data), 'url');
  }

  Future<void> revokeShareLink(int id) =>
      _api.delete('${ApiEndpoints.invoiceById(id)}/share');

  Future<String> paymentLink(int id) async {
    final response = await _api.post(
      '${ApiEndpoints.invoiceById(id)}/payment-link',
    );
    return jsonField<String>(jsonObject(response.data), 'payment_url');
  }

  Future<void> createEinvoice(int id) =>
      _api.post('${ApiEndpoints.invoiceById(id)}/einvoice');

  Future<AccountingState> accounting(int id) async {
    final response = await _api.get(
      '${ApiEndpoints.invoiceById(id)}/accounting',
    );
    final body = jsonObject(response.data);
    return (
      status: jsonField<String?>(body, 'status'),
      provider: jsonField<String?>(body, 'provider'),
    );
  }

  Future<void> syncAccounting(int id) =>
      _api.post('${ApiEndpoints.invoiceById(id)}/sync');
}

/// A failed byte download carries the server's message as bytes too.
DioException _readableError(DioException error) {
  final response = error.response;
  final data = response?.data;
  if (response == null || data is! List<int>) return error;
  final text = utf8.decode(data, allowMalformed: true);
  if (!text.startsWith('{')) return error;
  return error.copyWith(
    response: Response<dynamic>(
      requestOptions: response.requestOptions,
      statusCode: response.statusCode,
      data: jsonDecode(text),
    ),
  );
}
