import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/admin_manager.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

final managerRepositoryProvider = Provider<ManagerRepository>((ref) {
  return ManagerRepository(ref.watch(apiClientProvider));
});

class ManagerRepository {
  final ApiClient _api;

  ManagerRepository(this._api);

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _api.get(path, queryParameters: query);
    return jsonObject(response.data);
  }

  Future<ManagerDashboard> dashboard() async {
    // Not a record's `.wait`: that wraps a failure and loses the server's words.
    final [team, money] = await Future.wait([
      _get(ApiEndpoints.managerDashboard),
      _get(ApiEndpoints.leadsDashboard),
    ]);
    return ManagerDashboard.fromJson(team, money);
  }

  /// `{team: [...]}` of `/manager/team`, for the pickers in other screens.
  Future<Map<String, dynamic>> getTeam() async {
    final json = await _get(ApiEndpoints.managerTeam);
    jsonRows(json['team'], (row) => row);
    return json;
  }

  Future<List<({int id, String name})>> roster() async => jsonRows(
    (await getTeam())['team'],
    (m) => (id: m['id'] as int, name: m['full_name'] as String),
  );

  Future<TeamOverview> teamOverview() async {
    final [team, monitoring] = await Future.wait([
      _get(ApiEndpoints.managerTeam),
      _get(ApiEndpoints.managerMonitoring),
    ]);
    return TeamOverview.fromJson(team, monitoring);
  }

  Future<MemberPerformance> memberPerformance(int userId) async =>
      MemberPerformance.fromJson(
        await _get(ApiEndpoints.managerTeamPerformance(userId)),
      );

  Future<ManagerReport> report() async => ManagerReport.fromJson(
    await _get(ApiEndpoints.managerReportsPerformance),
  );

  /// The team's leads. A search goes to `/leads`, which can search but cannot
  /// filter by rep; the server scopes it to the active team just the same.
  Future<PageResult<TeamLead>> leads({
    required int skip,
    required int limit,
    String? status,
    int? memberId,
    String search = '',
  }) async {
    final searching = search.isNotEmpty;
    final json = await _get(
      searching ? ApiEndpoints.leads : ApiEndpoints.managerLeads,
      {
        'skip': skip,
        'limit': limit,
        'status': ?status,
        if (searching) 'search': search else 'member_id': ?memberId,
      },
    );
    return (
      items: searching
          ? jsonRows(json['items'], TeamLead.fromLeads)
          : jsonRows(json['leads'], TeamLead.fromManager),
      total: json['total'] as int,
    );
  }

  Future<void> reassignLead(int leadId, int newAssigneeId) async {
    await _api.post(
      ApiEndpoints.managerLeadReassign(leadId),
      queryParameters: {'new_assignee_id': newAssigneeId},
    );
  }

  Future<Map<String, dynamic>> getTeamInvoices({
    String? status,
    int skip = 0,
    int limit = 100,
  }) async {
    final json = await _get(ApiEndpoints.managerInvoices, {
      'skip': skip,
      'limit': limit,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    jsonRows(json['items'], (row) => row);
    return json;
  }

  Future<List<({int id, String name})>> companyTeams() async {
    final json = await _get(ApiEndpoints.managerTeams);
    return jsonRows(
      json['teams'],
      (t) => (id: t['id'] as int, name: t['name'] as String),
    );
  }

  Future<void> createTransferRequest({
    required int userId,
    required int targetTeamId,
    String reason = '',
  }) async {
    await _api.post(
      ApiEndpoints.managerTransferRequest,
      data: {
        'user_id': userId,
        'target_team_id': targetTeamId,
        if (reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  Future<void> removeTeamMember(int teamId, int userId) async {
    await _api.delete(ApiEndpoints.managerRemoveMember(teamId, userId));
  }

  Future<void> createTeamTask({
    required String title,
    required int assigneeId,
    required String dueDateYyyyMmDd,
    String priority = 'medium',
  }) async {
    await _api.post(
      ApiEndpoints.managerTasks,
      queryParameters: {
        'title': title,
        'assignee_id': assigneeId,
        'due_date': dueDateYyyyMmDd,
        'priority': priority,
      },
    );
  }
}
