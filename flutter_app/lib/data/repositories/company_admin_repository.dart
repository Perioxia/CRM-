import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

final companyAdminRepositoryProvider = Provider<CompanyAdminRepository>((ref) {
  return CompanyAdminRepository(ref.watch(apiClientProvider));
});

/// Every row [keep] accepts, for the filters the server does not offer.
Future<PageResult<T>> everyMatch<T>(
  PageFetcher<T> fetch,
  bool Function(T) keep,
) async {
  final all = <T>[];
  while (true) {
    final page = await fetch(all.length, 500);
    all.addAll(page.items);
    if (page.items.isEmpty || all.length >= page.total!) break;
  }
  final items = all.where(keep).toList();
  return (items: items, total: items.length);
}

class CompanyAdminRepository {
  final ApiClient _api;

  CompanyAdminRepository(this._api);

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
    int skip,
    int limit, [
    Map<String, dynamic> query = const {},
  ]) async {
    final json = await _get(path, {...query, 'skip': skip, 'limit': limit});
    return (items: jsonRows(json[key], parse), total: json['total'] as int);
  }

  /// The server's sentence about what happened, for the confirmation shown.
  String _message(Response<dynamic> response) =>
      jsonObject(response.data)['message'] as String;

  Future<AdminDashboard> dashboard() async =>
      AdminDashboard.fromJson(await _get(ApiEndpoints.adminDashboardStats));

  Future<PageResult<AdminUser>> users({
    required int skip,
    required int limit,
    String? status,
    String? role,
    String search = '',
  }) => _page(
    ApiEndpoints.adminUsers,
    'users',
    AdminUser.fromJson,
    skip,
    limit,
    {'status': ?status, 'role': ?role, if (search.isNotEmpty) 'search': search},
  );

  Future<AdminUserDetail> user(int id) async =>
      AdminUserDetail.fromJson(await _get(ApiEndpoints.adminUser(id)));

  /// The server fails on a user without a team unless `team_id` is sent, so it
  /// always is; 0 means no team.
  Future<void> updateUser(int id, {required int? teamId, String? role}) async {
    await _api.put(
      ApiEndpoints.adminUser(id),
      data: {'role': ?role, 'team_id': teamId ?? 0},
    );
  }

  /// `team_id` goes along for the same reason as in [updateUser].
  Future<void> setUserStatus(
    int id,
    String status, {
    required int? teamId,
  }) async {
    await _api.put(
      ApiEndpoints.adminUser(id),
      data: {'status': status, 'team_id': teamId ?? 0},
    );
  }

  Future<void> saveSoftphone(
    int id, {
    required String number,
    required bool ringMobile,
    required int? teamId,
  }) async {
    await _api.put(
      ApiEndpoints.adminUser(id),
      data: {
        'twilio_phone_number': number,
        'twilio_ring_mobile': ringMobile,
        'team_id': teamId ?? 0,
      },
    );
  }

  Future<void> setManagerOf(
    int userId, {
    required int teamId,
    int? managerId,
  }) async {
    await _api.put(
      ApiEndpoints.adminUser(userId),
      data: {'team_id': teamId, 'manager_id': ?managerId},
    );
  }

  Future<String> activateUser(int id) async =>
      _message(await _api.post(ApiEndpoints.adminUserActivate(id)));

  Future<String> disableUser(int id) async =>
      _message(await _api.post(ApiEndpoints.adminUserDisable(id)));

  Future<String> deleteUser(int id) async =>
      _message(await _api.delete(ApiEndpoints.adminUserDelete(id)));

  Future<PageResult<AdminTeam>> teams({
    required int skip,
    required int limit,
  }) =>
      _page(ApiEndpoints.adminTeams, 'teams', AdminTeam.fromJson, skip, limit);

  Future<List<AdminTeam>> allTeams() async {
    final all = <AdminTeam>[];
    while (true) {
      final page = await teams(skip: all.length, limit: 500);
      all.addAll(page.items);
      if (page.items.isEmpty || all.length >= page.total!) return all;
    }
  }

  Future<AdminTeamDetail> team(int id) async =>
      AdminTeamDetail.fromJson(await _get(ApiEndpoints.adminTeam(id)));

  Future<void> createTeam(String name) async {
    await _api.post(ApiEndpoints.adminTeams, data: {'name': name});
  }

  Future<void> renameTeam(int id, String name) async {
    await _api.put(ApiEndpoints.adminTeam(id), data: {'name': name});
  }

  Future<void> deleteTeam(int id) async {
    await _api.delete(ApiEndpoints.adminTeam(id));
  }

  /// Also how a manager is assigned: the team's manager is its member with that
  /// role, and the server allows one.
  Future<String> addTeamMember(int teamId, int userId) async => _message(
    await _api.post(
      ApiEndpoints.adminTeamMembers(teamId),
      data: {'user_id': userId},
    ),
  );

  Future<void> removeTeamMember(int teamId, int userId) async {
    await _api.delete(ApiEndpoints.adminTeamMember(teamId, userId));
  }

  Future<List<AdminTeamDetail>> hierarchy() async {
    final json = await _get(ApiEndpoints.adminHierarchy);
    return jsonRows(json['teams'], AdminTeamDetail.fromJson);
  }

  Future<PageResult<PendingSignup>> approvals({
    required int skip,
    required int limit,
  }) => _page(
    ApiEndpoints.adminApprovals,
    'approvals',
    PendingSignup.fromJson,
    skip,
    limit,
  );

  Future<void> approveSignup(int userId) async {
    await _api.post(ApiEndpoints.adminApprove(userId));
  }

  Future<void> rejectSignup(int userId, {String reason = ''}) async {
    await _api.post(
      ApiEndpoints.adminReject(userId),
      data: {if (reason.isNotEmpty) 'reason': reason},
    );
  }

  /// The endpoint is not paged; it returns every pending request.
  Future<List<TransferRequest>> pendingTransfers() async {
    final json = await _get(ApiEndpoints.adminTransferRequests, {
      'status': 'pending',
    });
    return jsonRows(json['requests'], TransferRequest.fromJson);
  }

  Future<void> decideTransfer(
    int id, {
    required bool approve,
    String comment = '',
  }) async {
    await _api.post(
      approve
          ? ApiEndpoints.adminTransferApprove(id)
          : ApiEndpoints.adminTransferReject(id),
      data: {
        'status': approve ? 'approved' : 'rejected',
        if (comment.isNotEmpty) 'admin_comment': comment,
      },
    );
  }

  Future<PageResult<Invite>> invites({required int skip, required int limit}) =>
      _page(ApiEndpoints.adminInvites, 'invites', Invite.fromJson, skip, limit);

  /// Returns whether the invite email went out.
  Future<bool> createInvite({
    required String email,
    required String name,
    required String phone,
    required String role,
    int? teamId,
  }) async {
    final response = await _api.post(
      ApiEndpoints.adminInvites,
      data: {
        'email': email,
        'full_name': name,
        'phone': phone,
        'role': role,
        'team_id': ?teamId,
      },
    );
    return jsonObject(response.data)['email_sent'] as bool;
  }

  Future<bool> resendInvite(int id) async {
    final response = await _api.post('${ApiEndpoints.adminInvites}/$id/resend');
    return jsonObject(response.data)['email_sent'] as bool;
  }

  Future<void> cancelInvite(int id) async {
    await _api.delete('${ApiEndpoints.adminInvites}/$id');
  }

  Future<PageResult<AuditEntry>> auditLog({
    required int skip,
    required int limit,
    required int days,
    String? action,
  }) => _page(
    ApiEndpoints.adminAuditLog,
    'logs',
    AuditEntry.fromJson,
    skip,
    limit,
    {'days': days, 'action': ?action},
  );

  Future<CompanySettings> settings() async =>
      CompanySettings.fromJson(await _get(ApiEndpoints.adminSettings));

  Future<void> updateSettings(Map<String, dynamic> body) async {
    await _api.put(ApiEndpoints.adminSettings, data: body);
  }
}
