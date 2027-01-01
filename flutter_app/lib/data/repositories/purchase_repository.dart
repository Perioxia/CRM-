import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/catalog_json.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';

final purchaseRepositoryProvider = Provider<PurchaseRepository>(
  (ref) => PurchaseRepository(ref.watch(apiClientProvider)),
);

typedef PurchaseInvoicePage = ({
  List<InvoiceRow> items,
  int total,
  InvoiceSummary summary,
});

class PurchaseRepository {
  PurchaseRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _api.get(path, queryParameters: query);
    return jsonObject(response.data);
  }

  Future<PurchaseDashboard> dashboard() async =>
      PurchaseDashboard.fromJson(await _get(ApiEndpoints.purchaseDashboard));

  Future<PurchaseMonitoring> monitoring() async =>
      PurchaseMonitoring.fromJson(await _get(ApiEndpoints.purchaseMonitoring));

  Future<CatalogPage<InvoiceRow>> sales({
    required int skip,
    required int limit,
    String? status,
  }) async {
    final body = await _get(ApiEndpoints.purchaseSales, {
      'skip': skip,
      'limit': limit,
      'status': ?status,
    });
    return (
      items: jsonList(body, 'sales').map(InvoiceRow.fromSale).toList(),
      total: jsonField<int>(body, 'total'),
    );
  }

  Future<SaleDetail> sale(int id) async =>
      SaleDetail.fromJson(await _get(ApiEndpoints.purchaseSale(id)));

  Future<void> approveSale(int id) =>
      _api.post(ApiEndpoints.purchaseSaleApprove(id));

  Future<void> rejectSale(int id, String reason) => _api.post(
    ApiEndpoints.purchaseSaleReject(id),
    queryParameters: {'reason': reason},
  );

  Future<PurchaseInvoicePage> invoices({
    required int skip,
    required int limit,
    String? status,
  }) async {
    final body = await _get(ApiEndpoints.purchaseInvoices, {
      'skip': skip,
      'limit': limit,
      'status': ?status,
    });
    return (
      items: jsonList(body, 'invoices').map(InvoiceRow.fromPurchase).toList(),
      total: jsonField<int>(body, 'total'),
      summary: InvoiceSummary.fromJson(jsonObject(body['summary'])),
    );
  }

  Future<InvoiceDoc> invoice(int id) async =>
      InvoiceDoc.fromPurchase(await _get(ApiEndpoints.purchaseInvoice(id)));

  /// Returns the new invoice's id.
  Future<int> createInvoice(Map<String, dynamic> body) async {
    final response = await _api.post(ApiEndpoints.purchaseInvoices, data: body);
    return jsonField<int>(jsonObject(response.data), 'id');
  }

  /// The three writes below answer `{message}`, which is shown as it is.
  Future<String> _message(
    String path, {
    Map<String, dynamic>? query,
    Options? options,
  }) async {
    final response = await _api.post(
      path,
      queryParameters: query,
      options: options,
    );
    return jsonField<String>(jsonObject(response.data), 'message');
  }

  /// The server answers once the mail server has, which can take a while.
  static final _emailOptions = Options(
    receiveTimeout: const Duration(seconds: 60),
  );

  Future<String> sendInvoice(int id) =>
      _message(ApiEndpoints.purchaseInvoiceSend(id), options: _emailOptions);

  Future<String> markPaid(
    int id, {
    required String paymentDate,
    required String paymentMethod,
    String reference = '',
  }) => _message(
    ApiEndpoints.purchaseInvoiceMarkPaid(id),
    query: {
      'payment_date': paymentDate,
      'payment_method': paymentMethod,
      if (reference.isNotEmpty) 'reference': reference,
    },
  );

  Future<String> sendReminder(int id) => _message(
    ApiEndpoints.purchaseInvoiceReminder(id),
    options: _emailOptions,
  );
}
