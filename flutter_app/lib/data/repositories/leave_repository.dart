import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/admin_leave.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

final leaveRepositoryProvider = Provider<LeaveRepository>((ref) {
  return LeaveRepository(ref.watch(apiClientProvider));
});

class LeaveRepository {
  final ApiClient _api;

  LeaveRepository(this._api);

  Future<PageResult<Leave>> leaves({
    required int skip,
    required int limit,
  }) async {
    final response = await _api.get(
      ApiEndpoints.leaves,
      queryParameters: {'skip': skip, 'limit': limit},
    );
    final json = jsonObject(response.data);
    return (
      items: jsonRows(json['items'], Leave.fromJson),
      total: json['total'] as int,
    );
  }

  /// Sends each day at UTC midnight, as the web does, so the server stores the
  /// day that was picked whatever the phone's time zone.
  Future<void> request({
    required DateTime from,
    required DateTime to,
    String reason = '',
  }) async {
    await _api.post(
      ApiEndpoints.leaves,
      data: {
        'from_date': '${formatApiDate(from)}T00:00:00Z',
        'to_date': '${formatApiDate(to)}T00:00:00Z',
        if (reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  /// [status] is `Approved` or `Rejected`.
  Future<void> decide(int id, String status) async {
    await _api.post(ApiEndpoints.leaveApprove(id), data: {'status': status});
  }
}
