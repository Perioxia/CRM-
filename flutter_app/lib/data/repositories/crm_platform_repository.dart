import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/platform_api_client.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

final crmPlatformRepositoryProvider = Provider<CrmPlatformRepository>((ref) {
  return CrmPlatformRepository(ref.watch(platformApiClientProvider));
});

/// The most log rows one request returns; the endpoint has no offset.
const platformLogLimit = 1000;

class CrmPlatformRepository {
  final PlatformApiClient _api;

  CrmPlatformRepository(this._api);

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _api.get(path, queryParameters: query);
    return jsonObject(response.data);
  }

  Future<PlatformOperator> me() async =>
      PlatformOperator.fromJson(await _get(ApiEndpoints.platformAuthMe));

  Future<PlatformMetrics> metrics() async => PlatformMetrics.fromJson(
    await _get(ApiEndpoints.platformMetricsDashboard),
  );

  /// Every company that is past signup when [status] is omitted; pass a
  /// status such as `pending` to filter server-side. The endpoint is not paged.
  Future<List<PlatformCompany>> companies({String? status}) async {
    final json = await _get(
      ApiEndpoints.platformCompanies,
      status == null ? null : {'status': status},
    );
    return jsonRows(json['companies'], PlatformCompany.listed);
  }

  Future<List<PlatformCompany>> pendingCompanies() async {
    final json = await _get(ApiEndpoints.platformCompaniesPending);
    return jsonRows(json['companies'], PlatformCompany.pending);
  }

  Future<PlatformCompanyDetail> company(int id) async =>
      PlatformCompanyDetail.fromJson(
        await _get(ApiEndpoints.platformCompany(id)),
      );

  Future<void> approveCompany(int id) async {
    await _api.post(ApiEndpoints.platformCompanyApprove(id));
  }

  Future<void> rejectCompany(int id, {String reason = ''}) async {
    await _api.post(
      ApiEndpoints.platformCompanyReject(id),
      queryParameters: {if (reason.isNotEmpty) 'reason': reason},
    );
  }

  Future<void> setCompanyStatus(int id, String status) async {
    await _api.patch(
      ApiEndpoints.platformCompanyStatus(id),
      queryParameters: {'new_status': status},
    );
  }

  Future<List<PlatformPlan>> plans() async {
    final json = await _get(ApiEndpoints.platformPlans);
    return jsonRows(json['plans'], PlatformPlan.fromJson);
  }

  Future<({List<PlatformLog> logs, int total})> logs(int days) async {
    final json = await _get(ApiEndpoints.platformLogs, {
      'days': days,
      'limit': platformLogLimit,
    });
    return (
      logs: jsonRows(json['logs'], PlatformLog.fromJson),
      total: json['total'] as int,
    );
  }
}
