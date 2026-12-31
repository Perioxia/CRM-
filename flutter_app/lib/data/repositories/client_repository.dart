import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/client.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

final clientRepositoryProvider = Provider<ClientRepository>((ref) {
  return ClientRepository(ref.watch(apiClientProvider));
});

class ClientRepository {
  final ApiClient _api;

  ClientRepository(this._api);

  static const _accounts = '/api/accounts';
  static String _churn(int id) => '/api/clients/$id/churn';

  Future<({List<Client> items, int total})> getClientPage({
    required int skip,
    required int limit,
    String? search,
  }) async {
    final response = await _api.get(
      ApiEndpoints.clients,
      queryParameters: {
        'skip': skip,
        'limit': limit,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );
    final body = jsonObject(response.data);
    return (
      items: jsonRows(body['items'], Client.fromJson),
      total: body['total'] as int,
    );
  }

  Future<List<Client>> getClients({int skip = 0, int limit = 20}) async =>
      (await getClientPage(skip: skip, limit: limit)).items;

  Future<ClientDetail> getClient(int id) async {
    final response = await _api.get(ApiEndpoints.clientById(id));
    return ClientDetail.fromJson(jsonObject(response.data));
  }

  Future<void> updateClient(int id, Map<String, dynamic> data) =>
      _api.put(ApiEndpoints.clientById(id), data: data);

  Future<Churn> getChurn(int id) async {
    final response = await _api.get(_churn(id));
    return Churn.fromJson(jsonObject(response.data));
  }

  Future<List<AccountOption>> getAccounts() async {
    final response = await _api.get(_accounts);
    return jsonRows(jsonObject(response.data)['items'], AccountOption.fromJson);
  }

  Future<AccountOption> createAccount(String name) async {
    final response = await _api.post(_accounts, data: {'name': name});
    return AccountOption.fromJson(jsonObject(response.data));
  }

  Future<void> addNote(int id, String content) =>
      _api.post(ApiEndpoints.clientNotes(id), data: {'content': content});
}
