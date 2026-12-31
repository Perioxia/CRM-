import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/account.dart';

const _accounts = '/api/accounts';

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(ref.watch(apiClientProvider)),
);

class AccountRepository {
  AccountRepository(this._api);

  final ApiClient _api;

  /// The server returns every account; it does not page.
  Future<List<Account>> list({String search = ''}) async {
    final response = await _api.get<Map<String, dynamic>>(
      _accounts,
      queryParameters: {if (search.isNotEmpty) 'search': search},
    );
    return [
      for (final row in response.data!['items'] as List)
        Account.fromJson(row as Map<String, dynamic>),
    ];
  }

  Future<Account> get(int id) async {
    final response = await _api.get<Map<String, dynamic>>('$_accounts/$id');
    return Account.fromJson(response.data!);
  }

  Future<void> create(Map<String, dynamic> data) =>
      _api.post<dynamic>(_accounts, data: data);

  Future<void> update(int id, Map<String, dynamic> data) =>
      _api.patch<dynamic>('$_accounts/$id', data: data);

  Future<void> enrich(int id) => _api.post<dynamic>('$_accounts/$id/enrich');

  Future<void> delete(int id) => _api.delete<dynamic>('$_accounts/$id');
}
