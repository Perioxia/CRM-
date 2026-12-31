import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

const _onboarding = '/api/onboarding';
const _reports = '/api/reports';
const _dashboard = '/api/dashboards/default';
const _schedule = '/api/settings/report-schedule';

final insightsRepositoryProvider = Provider<InsightsRepository>(
  (ref) => InsightsRepository(ref.watch(apiClientProvider)),
);

class InsightsRepository {
  InsightsRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _api.get(path, queryParameters: query);
    return jsonObject(response.data);
  }

  Future<Onboarding> onboarding() async =>
      Onboarding.fromJson(await _get('$_onboarding/status'));

  Future<void> loadSampleData() async {
    await _api.post<dynamic>('$_onboarding/sample-data');
  }

  Future<void> dismissOnboarding() async {
    await _api.post<dynamic>('$_onboarding/dismiss');
  }

  Future<LeadReport> customReport(ReportFilters filters) async =>
      LeadReport.fromJson(
        await _get('/api/md/reports/custom', {
          'start_date': ?filters.startDate,
          'end_date': ?filters.endDate,
          'source': ?filters.source,
          'service_type': ?filters.product,
          'group_by': filters.groupBy,
        }),
      );

  /// Every saved report of the company.
  Future<List<SavedReport>> savedReports() async {
    final reports = <SavedReport>[];
    while (true) {
      final json = await _get(_reports, {'skip': reports.length, 'limit': 500});
      final page = jsonRows(json['items'], SavedReport.fromJson);
      reports.addAll(page);
      if (page.isEmpty || reports.length >= (json['total'] as int)) {
        return reports;
      }
    }
  }

  /// Returns the new report's id.
  Future<int> saveReport({
    required String name,
    required ReportType type,
    required ReportFilters filters,
  }) async {
    final response = await _api.post<dynamic>(
      _reports,
      data: {
        'name': name,
        'report_type': type.wire,
        'filters': filters.toJson(type),
      },
    );
    return jsonObject(response.data)['id'] as int;
  }

  Future<void> deleteReport(int id) async {
    await _api.delete<dynamic>('$_reports/$id');
  }

  Future<ReportResult> runReport(int id, ReportType type) async =>
      ReportResult.fromJson(type, await _get('$_reports/$id/run'));

  Future<CsvFile> reportCsv(int id) => _csv('$_reports/$id/csv', 'report.csv');

  Future<CsvFile> clientsCsv() =>
      _csv('/api/export/clients', 'clients_export.csv');

  Future<CsvFile> _csv(String path, String fallbackName) async {
    try {
      final response = await _api.dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
      final disposition = response.headers.value('content-disposition') ?? '';
      final name = RegExp('filename="?([^"]+)"?')
          .firstMatch(disposition)
          ?.group(1);
      return (
        bytes: Uint8List.fromList(response.data!),
        name: name ?? fallbackName,
      );
    } on DioException catch (error) {
      throw ApiException.fromDioError(_decoded(error));
    }
  }

  /// A bytes request also receives its error body as bytes.
  DioException _decoded(DioException error) {
    final response = error.response;
    final body = response?.data;
    if (response == null || body is! List<int>) return error;
    Object? json;
    try {
      json = jsonDecode(utf8.decode(body));
    } on FormatException {
      return error;
    }
    return error.copyWith(
      response: Response<dynamic>(
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        data: json,
      ),
    );
  }

  Future<ReportDashboard> dashboard() async {
    final json = await _get(_dashboard);
    return (
      name: json['name'] as String,
      widgets: jsonRows(json['widgets'], DashboardWidgetRow.fromJson),
    );
  }

  Future<void> pinWidget(int reportId, String visualization) async {
    await _api.post<dynamic>(
      '$_dashboard/widgets',
      data: {'saved_report_id': reportId, 'visualization': visualization},
    );
  }

  Future<void> moveWidget(int widgetId, int position) async {
    await _api.patch<dynamic>(
      '$_dashboard/widgets/$widgetId',
      data: {'position': position},
    );
  }

  Future<void> removeWidget(int widgetId) async {
    await _api.delete<dynamic>('$_dashboard/widgets/$widgetId');
  }

  Future<ReportSchedule> schedule() async =>
      ReportSchedule.fromJson(await _get(_schedule));

  Future<void> saveSchedule({
    required bool enabled,
    required String frequency,
    int? reportId,
  }) async {
    await _api.put<dynamic>(
      _schedule,
      data: {
        'enabled': enabled,
        'frequency': frequency,
        'saved_report_id': reportId,
      },
    );
  }

  Future<MdClientSummary> mdClientSummary() async =>
      MdClientSummary.fromJson(await _get('/api/md/clients', {'limit': 1}));
}
