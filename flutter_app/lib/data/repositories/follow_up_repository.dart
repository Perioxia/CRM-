import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/follow_up.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

final followUpRepositoryProvider = Provider<FollowUpRepository>((ref) {
  return FollowUpRepository(ref.watch(apiClientProvider));
});

class FollowUpRepository {
  final ApiClient _api;

  FollowUpRepository(this._api);

  static const pageSize = 500;

  /// Every follow-up in scope. `/today` and `/overdue` carry no lead id and use
  /// the server's UTC day, so the screen groups this list itself.
  Future<List<FollowUp>> getAll() async {
    final rows = <FollowUp>[];
    while (true) {
      final response = await _api.get(
        ApiEndpoints.followUps,
        queryParameters: {'skip': rows.length, 'limit': pageSize},
      );
      final body = jsonObject(response.data);
      final page = jsonRows(body['items'], FollowUp.fromJson);
      rows.addAll(page);
      if (page.isEmpty || rows.length >= (body['total'] as int)) return rows;
    }
  }

  Future<void> create(Map<String, dynamic> data) =>
      _api.post(ApiEndpoints.followUps, data: data);

  Future<void> complete(int id, String outcome) =>
      _api.post(ApiEndpoints.followUpComplete(id), data: {'outcome': outcome});

  Future<void> reschedule(int id, {required String date, String? time}) =>
      _api.post(
        ApiEndpoints.followUpReschedule(id),
        data: {'new_date': date, 'new_time': ?time},
      );
}
