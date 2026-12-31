import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

final mdRepositoryProvider = Provider<MdRepository>((ref) {
  return MdRepository(ref.watch(apiClientProvider));
});

class MdRepository {
  final ApiClient _api;

  MdRepository(this._api);

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _api.get(path, queryParameters: query);
    return jsonObject(response.data);
  }

  Future<PageResult<T>> _page<T>(
    String path,
    String key,
    T Function(Map<String, dynamic>) parse,
    Map<String, dynamic> query,
  ) async {
    final json = await _get(path, query);
    return (items: jsonRows(json[key], parse), total: json['total'] as int);
  }

  Future<MdDashboard> dashboard() async =>
      MdDashboard.fromJson(await _get(ApiEndpoints.mdDashboard));

  Future<MdRevenue> revenue() async =>
      MdRevenue.fromJson(await _get(ApiEndpoints.mdRevenue));

  Future<List<MdTeam>> teams() async {
    final json = await _get(ApiEndpoints.mdTeams);
    return jsonRows(json['teams'], MdTeam.fromJson);
  }

  Future<MdSales> sales() async =>
      MdSales.fromJson(await _get(ApiEndpoints.mdSales));

  Future<MdMonitoring> monitoring() async =>
      MdMonitoring.fromJson(await _get(ApiEndpoints.mdMonitoring));

  Future<PageResult<MdEmployee>> employees({
    required int skip,
    required int limit,
    String search = '',
  }) => _page(ApiEndpoints.mdEmployeeLookup, 'employees', MdEmployee.fromJson, {
    'skip': skip,
    'limit': limit,
    if (search.isNotEmpty) 'search': search,
  });

  /// Employees whose printed code holds [code]. The server searches names and
  /// emails only, so every page is read.
  Future<List<MdEmployee>> employeesByCode(String code) async {
    final wanted = code.replaceAll(' ', '').toLowerCase();
    final found = <MdEmployee>[];
    var skip = 0;
    while (true) {
      final page = await employees(skip: skip, limit: 500);
      found.addAll(
        page.items.where((e) => e.code.toLowerCase().contains(wanted)),
      );
      skip += page.items.length;
      if (page.items.isEmpty || skip >= page.total!) return found;
    }
  }

  Future<MdEmployeeDetail> employee(int userId) async =>
      MdEmployeeDetail.fromJson(
        await _get(ApiEndpoints.mdEmployeeDetail(userId)),
      );

  Future<void> requestTransfer({
    required int userId,
    required int targetTeamId,
    String reason = '',
  }) async {
    await _api.post(
      ApiEndpoints.mdTransferRequest,
      data: {
        'user_id': userId,
        'target_team_id': targetTeamId,
        if (reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  Future<PageResult<MdInvoice>> invoices({
    required int skip,
    required int limit,
    String? status,
  }) => _page(ApiEndpoints.mdInvoices, 'invoices', MdInvoice.fromJson, {
    'skip': skip,
    'limit': limit,
    'status': ?status,
  });

  /// Company-wide for an MD. `/clients` rather than `/md/clients`: it can search.
  Future<PageResult<MdClient>> clients({
    required int skip,
    required int limit,
    String search = '',
  }) => _page(ApiEndpoints.clients, 'items', MdClient.fromJson, {
    'skip': skip,
    'limit': limit,
    if (search.isNotEmpty) 'search': search,
  });

  /// Everyone who earns points: reads every page, so the list can be searched.
  Future<MdPoints> points(String period) async {
    final people = <MdPointsRow>[];
    while (true) {
      final json = await _get(ApiEndpoints.mdPoints, {
        'period': period,
        'skip': people.length,
        'limit': 500,
      });
      final page = jsonRows(json['performance'], MdPointsRow.fromJson);
      people.addAll(page);
      if (page.isEmpty || people.length >= (json['total'] as int)) {
        final summary = jsonObject(json['summary']);
        return MdPoints(
          people: people,
          totalPoints: summary['totalPoints'] as int,
          totalBonus: summary['totalBonus'] as num,
          topPerformer: summary['topPerformer'] as String,
          topTier: summary['topTier'] as String,
          topPoints: summary['topPoints'] as int,
          tierCount: summary['tierCount'] as int,
        );
      }
    }
  }

  Future<List<MdLeader>> monthlyPerformance(DateTime month) async {
    final json = await _get(ApiEndpoints.mdPerformanceMonthly, {
      'year': month.year,
      'month': month.month,
    });
    return jsonRows(json['leaderboard'], MdLeader.fromJson);
  }
}
