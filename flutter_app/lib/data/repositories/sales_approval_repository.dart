import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/sales_approval.dart';

final salesApprovalRepositoryProvider = Provider<SalesApprovalRepository>(
  (ref) => SalesApprovalRepository(ref.watch(apiClientProvider)),
);

class SalesApprovalRepository {
  SalesApprovalRepository(this._api);

  final ApiClient _api;

  Future<PendingApprovals> pending() async {
    final response = await _api.get<Map<String, dynamic>>(
      '/api/approvals/pending',
    );
    List<SalesApproval> rows(
      String key,
      SalesApproval Function(Map<String, dynamic>) parse,
    ) => [
      for (final row in response.data![key] as List)
        parse(row as Map<String, dynamic>),
    ];
    return (
      quotes: rows('quotes', SalesApproval.quote),
      deals: rows('deals', SalesApproval.deal),
    );
  }
}
