import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

final leadRepositoryProvider = Provider<LeadRepository>((ref) {
  return LeadRepository(ref.watch(apiClientProvider));
});

class LeadRepository {
  final ApiClient _api;

  LeadRepository(this._api);

  static const _trash = '/api/leads/trash';
  static const _duplicates = '/api/leads/duplicates';
  static const _teamMembers = '/api/leads/team-members';
  static String _release(int id) => '/api/leads/$id/release';
  static String _restore(int id) => '/api/leads/$id/restore';
  static String _purge(int id) => '/api/leads/$id/purge';
  static String _merge(int id) => '/api/leads/$id/merge';
  static String _score(int id) => '/api/leads/$id/score';

  Future<({List<Lead> items, int total})> getLeads({
    required int skip,
    required int limit,
    bool claimed = false,
    bool unassigned = false,
    String? search,
    String? status,
  }) async {
    final response = await _api.get(
      ApiEndpoints.leads,
      queryParameters: {
        'skip': skip,
        'limit': limit,
        if (claimed) 'claimed': true,
        if (unassigned) 'unassigned': true,
        if (search != null && search.isNotEmpty) 'search': search,
        'status': ?status,
      },
    );
    final body = jsonObject(response.data);
    return (
      items: jsonRows(body['items'], Lead.fromJson),
      total: body['total'] as int,
    );
  }

  Future<LeadDetail> getLead(int id) async {
    final response = await _api.get(ApiEndpoints.leadById(id));
    return LeadDetail.fromJson(jsonObject(response.data));
  }

  /// The owner of the new lead, or null when it went to the pool.
  Future<int?> createLead(Map<String, dynamic> data) async {
    final response = await _api.post(ApiEndpoints.leads, data: data);
    return jsonObject(response.data)['assigned_to_id'] as int?;
  }

  Future<void> updateLead(int id, Map<String, dynamic> data) =>
      _api.put(ApiEndpoints.leadById(id), data: data);

  Future<void> claim(int id) => _api.post(ApiEndpoints.leadClaim(id));

  Future<void> release(int id) => _api.post(_release(id));

  Future<int> convert(int id) async {
    final response = await _api.post(ApiEndpoints.leadConvert(id));
    return jsonObject(response.data)['client_id'] as int;
  }

  Future<void> moveToTrash(int id) => _api.delete(ApiEndpoints.leadById(id));

  /// The server returns at most the 200 most recently deleted.
  Future<List<TrashedLead>> getTrash() async {
    final response = await _api.get(_trash);
    return jsonRows(jsonObject(response.data)['items'], TrashedLead.fromJson);
  }

  Future<void> restore(int id) => _api.post(_restore(id));

  Future<void> purge(int id) => _api.post(_purge(id));

  Future<List<DuplicateLead>> getDuplicates(int id) async {
    final response = await _api.get(
      _duplicates,
      queryParameters: {'lead_id': id},
    );
    return jsonRows(jsonObject(response.data)['items'], DuplicateLead.fromJson);
  }

  Future<void> merge({required int keepId, required int sourceId}) =>
      _api.post(_merge(keepId), data: {'source_id': sourceId});

  Future<LeadScore> getScore(int id) async {
    final response = await _api.get(_score(id));
    return LeadScore.fromJson(jsonObject(response.data));
  }

  /// Sales executives of the active team (manager) or the company (md).
  Future<List<Teammate>> getTeamMembers({int? teamId}) async {
    final response = await _api.get(
      _teamMembers,
      queryParameters: {'team_id': ?teamId},
    );
    return jsonRows(jsonObject(response.data)['members'], Teammate.fromJson);
  }

  Future<void> addNote(int id, String content) =>
      _api.post(ApiEndpoints.leadNotes(id), data: {'content': content});
}
