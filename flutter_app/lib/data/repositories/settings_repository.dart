import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/data/models/settings.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(apiClientProvider)),
);

/// Company setup: security, integrations, routing, scoring and custom fields.
class SettingsRepository {
  SettingsRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async =>
      jsonObject((await _api.get<dynamic>(path, queryParameters: query)).data);

  Future<Map<String, dynamic>> _post(String path, [Object? body]) async =>
      jsonObject((await _api.post<dynamic>(path, data: body)).data);

  Future<Map<String, dynamic>> _put(String path, Object body) async =>
      jsonObject((await _api.put<dynamic>(path, data: body)).data);

  Future<List<T>> _rows<T>(
    String path,
    String key,
    T Function(Map<String, dynamic>) parse, [
    Map<String, dynamic>? query,
  ]) async => jsonRows((await _get(path, query))[key], parse);

  Future<bool> require2fa() async =>
      (await _get('/api/company/security'))['require_2fa'] as bool;

  Future<void> setRequire2fa(bool value) async {
    await _api.patch<dynamic>(
      '/api/company/security',
      data: {'require_2fa': value},
    );
  }

  Future<({int tasks, int followUps})> runReminders() async {
    final json = await _post('/api/reminders/run');
    return (tasks: json['tasks'] as int, followUps: json['follow_ups'] as int);
  }

  Future<List<FieldDef>> customFields() =>
      _rows('/api/custom-fields', 'items', FieldDef.fromJson);

  Future<void> createCustomField(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/api/custom-fields', data: body);
  }

  /// The signed-in person's own data, as the server sends it.
  Future<Map<String, dynamic>> myData() => _get('/api/privacy/me');

  Future<int> retentionDays() async =>
      (await _get('/api/privacy/retention'))['retention_days'] as int;

  Future<void> saveRetention(int days) async {
    await _put('/api/privacy/retention', {'retention_days': days});
  }

  Future<int> applyRetention() async =>
      (await _post('/api/privacy/retention/apply'))['erased'] as int;

  Future<List<ApiKeyInfo>> apiKeys() =>
      _rows('/api/api-keys', 'items', ApiKeyInfo.fromJson);

  /// Returns the token, which the server never sends again.
  Future<String> createApiKey(String name, String access) async =>
      (await _post('/api/api-keys', {'name': name, 'access': access}))['token']
          as String;

  Future<void> revokeApiKey(int id) async {
    await _api.delete<dynamic>('/api/api-keys/$id');
  }

  Future<List<WebhookEndpoint>> webhooks() =>
      _rows('/api/webhooks/endpoints', 'items', WebhookEndpoint.fromJson);

  /// Returns the signing secret, which the server never sends again.
  Future<String> createWebhook(String url) async =>
      (await _post('/api/webhooks/endpoints', {'url': url}))['secret']
          as String;

  Future<void> deleteWebhook(int id) async {
    await _api.delete<dynamic>('/api/webhooks/endpoints/$id');
  }

  Future<SamlConfig> saml() async =>
      SamlConfig.fromJson(await _get('/api/saml/config'));

  Future<void> saveSaml(Map<String, dynamic> body) async {
    await _put('/api/saml/config', body);
  }

  Future<AccountingState> accounting() async => AccountingState.fromJson(
    await _get('/api/accounting/connection'),
    await _get('/api/accounting/items'),
  );

  /// Returns whether the connection pushes to a real Tally gateway.
  Future<bool> connectAccounting(Map<String, dynamic> body) async =>
      (await _put('/api/accounting/connection', body))['live'] as bool;

  Future<void> disconnectAccounting() async {
    await _api.delete<dynamic>('/api/accounting/connection');
  }

  Future<({int pushed, int skipped, int unchanged, int failed})>
  syncAccounting() async {
    final json = await _post('/api/accounting/sync');
    return (
      pushed: json['pushed'] as int,
      skipped: json['skipped'] as int,
      unchanged: json['unchanged'] as int,
      failed: json['failed'] as int,
    );
  }

  Future<EinvoiceConnection> einvoice() async =>
      EinvoiceConnection.fromJson(await _get('/api/einvoice/connection'));

  Future<void> saveEinvoice(Map<String, dynamic> body) async {
    await _put('/api/einvoice/connection', body);
  }

  Future<List<Territory>> territories() =>
      _rows('/api/territories', 'items', Territory.fromJson);

  /// The web asks the MD and the admin routers, each open to its own role.
  Future<List<TeamOption>> teams({required bool md}) async {
    const limit = 500;
    return _rows(
      md ? '/api/md/teams' : '/api/admin/teams',
      'teams',
      (t) => (id: t['id'] as int, name: t['name'] as String),
      md ? null : {'limit': limit},
    );
  }

  Future<void> createTerritory(String name, int teamId, int priority) async {
    await _api.post<dynamic>(
      '/api/territories',
      data: {'name': name, 'team_id': teamId, 'priority': priority},
    );
  }

  Future<void> deleteTerritory(int id) async {
    await _api.delete<dynamic>('/api/territories/$id');
  }

  Future<void> addTerritoryRule(int id, String field, String value) async {
    await _api.post<dynamic>(
      '/api/territories/$id/rules',
      data: {'match_field': field, 'match_value': value},
    );
  }

  Future<void> deleteTerritoryRule(int territoryId, int ruleId) async {
    await _api.delete<dynamic>('/api/territories/$territoryId/rules/$ruleId');
  }

  Future<SandboxStatus> sandbox() async =>
      SandboxStatus.fromJson(await _get('/api/sandbox'));

  Future<SandboxLogin> createSandbox() async =>
      SandboxLogin.fromJson(await _post('/api/sandbox'));

  Future<void> destroySandbox() async {
    await _api.delete<dynamic>('/api/sandbox');
  }

  Future<List<ScoringRule>> scoringRules(String entity) => _rows(
    '/api/scoring/rules',
    'items',
    ScoringRule.fromJson,
    {'entity_type': entity},
  );

  Future<void> createScoringRule(Map<String, dynamic> body) async {
    await _api.post<dynamic>('/api/scoring/rules', data: body);
  }

  Future<void> deleteScoringRule(int id) async {
    await _api.delete<dynamic>('/api/scoring/rules/$id');
  }

  Future<int> recomputeScores(String entity) async =>
      (await _post('/api/scoring/recompute', {
            'entity_type': entity,
          }))['updated']
          as int;

  Future<Predictions> predictions() async {
    final models = await _rows(
      '/api/predictions/models',
      'items',
      (m) => (
        kind: m['kind'] as String,
        model: (
          trained: m['model'] == 'trained',
          samples: m['sample_count'] as int,
          baseRate: m['base_rate'] as num,
        ),
      ),
    );
    return Predictions(
      model: models.where((m) => m.kind == 'deal_convert').firstOrNull?.model,
      churn: await _rows(
        '/api/predictions/churn',
        'items',
        ChurnClient.fromJson,
      ),
    );
  }

  /// [weights] is feature -> value -> win rate.
  Future<({bool trained, int samples, Map<String, Map<String, num>> weights})>
  trainModel() async {
    final json = await _post('/api/predictions/train', {
      'kind': 'deal_convert',
    });
    return (
      trained: json['model'] == 'trained',
      samples: json['sample_count'] as int,
      weights: {
        for (final entry in jsonObject(json['weights']).entries)
          entry.key: Map<String, num>.from(entry.value as Map),
      },
    );
  }

  Future<List<MarketplaceApp>> marketplace() =>
      _rows('/api/marketplace/apps', 'apps', MarketplaceApp.fromJson);

  Future<void> installApp(String slug) async {
    await _api.post<dynamic>('/api/marketplace/apps/$slug/install');
  }

  Future<void> uninstallApp(String slug) async {
    await _api.delete<dynamic>('/api/marketplace/apps/$slug');
  }
}
