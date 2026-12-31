import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/data/repositories/activity_repository.dart';

const _leadForms = '/api/lead-forms';
const _sheets = '/api/import/sheets';
const _customFields = '/api/custom-fields';
const _users = '/api/users';

/// The website lead form and chat widget of the company.
class LeadForm {
  const LeadForm({
    required this.publicPath,
    required this.embedScriptPath,
    required this.teams,
    this.defaultTeamId,
  });

  final String publicPath;
  final String embedScriptPath;
  final int? defaultTeamId;

  /// Filled only for admin and md, who may change the default team.
  final List<({int id, String name})> teams;

  factory LeadForm.fromJson(Map<String, dynamic> json) => LeadForm(
    publicPath: json['public_path'] as String,
    embedScriptPath: json['embed_script_path'] as String,
    defaultTeamId: json['default_team_id'] as int?,
    teams: jsonRows(
      json['teams'],
      (team) => (id: team['id'] as int, name: team['name'] as String),
    ),
  );
}

/// The record's custom values, as text.
Map<String, String?> customValues(Object? json) => {
  for (final entry in (json as Map<String, dynamic>).entries)
    entry.key: entry.value?.toString(),
};

class CustomFieldDef {
  const CustomFieldDef({
    required this.name,
    required this.key,
    required this.type,
    required this.options,
    required this.isActive,
  });

  final String name;
  final String key;

  /// `text`, `number`, `date` or `picklist`.
  final String type;
  final List<String> options;
  final bool isActive;

  factory CustomFieldDef.fromJson(Map<String, dynamic> json) => CustomFieldDef(
    name: json['name'] as String,
    key: json['field_key'] as String,
    type: json['field_type'] as String,
    options: [
      for (final option in json['options'] as List? ?? const [])
        option as String,
    ],
    isActive: json['is_active'] as bool,
  );
}

/// The signed-in person's mailbox or calendar connection.
typedef Connection = ({bool connected, String? email});

class RecordToolsRepository {
  RecordToolsRepository(this._api);

  final ApiClient _api;

  Future<LeadForm> leadForm() async {
    final response = await _api.get(_leadForms);
    return LeadForm.fromJson(jsonObject(response.data));
  }

  Future<void> setLeadFormTeam(int? teamId) =>
      _api.patch(_leadForms, data: {'default_team_id': teamId});

  /// Pulls new rows of the company's lead sheet when it has not been read for
  /// two minutes. Returns how many leads were created. Admin and md only.
  Future<int> syncStaleLeadSheet() async {
    final response = await _api.get(_sheets);
    final status = jsonObject(response.data);
    if (!status.containsKey('url')) {
      throw const FormatException('url is missing');
    }
    if (status['url'] == null) return 0;
    final last = parseApiDate(status['last_synced_at']);
    if (last != null &&
        DateTime.now().difference(last) <= const Duration(minutes: 2)) {
      return 0;
    }
    final synced = await _api.post(
      '$_sheets/sync',
      options: Options(receiveTimeout: const Duration(seconds: 90)),
    );
    return jsonObject(synced.data)['created'] as int;
  }

  /// Everything held about a lead (`leads`) or client (`clients`).
  Future<Object?> exportPersonalData(String kind, int id) async {
    final response = await _api.get('/api/privacy/export/$kind/$id');
    return response.data;
  }

  Future<void> erasePersonalData(String kind, int id) =>
      _api.post('/api/privacy/erase/$kind/$id');

  /// Fills blank company details from the email or website domain.
  Future<void> enrichLead(int id) => _api.post(
    '${ApiEndpoints.leadById(id)}/enrich',
    options: Options(receiveTimeout: const Duration(seconds: 60)),
  );

  /// [entity] is `lead`, `deal` or `client`.
  Future<List<CustomFieldDef>> customFields(String entity) async {
    final response = await _api.get(
      _customFields,
      queryParameters: {'entity_type': entity},
    );
    return jsonRows(
      jsonObject(response.data)['items'],
      CustomFieldDef.fromJson,
    );
  }

  Future<Connection> _connection(String path) async {
    final response = await _api.get(path);
    final body = jsonObject(response.data);
    return (
      connected: body['connected'] as bool,
      email: body['email'] as String?,
    );
  }

  Future<Connection> mailbox() => _connection('/api/mailbox');

  Future<Connection> calendar() => _connection('/api/calendar');

  Future<void> sendEmail(
    ActivityParent parent, {
    required String subject,
    required String body,
    String? toEmail,
  }) async {
    final response = await _api.post(
      '/api/emails',
      data: {
        'subject': subject,
        'body': body,
        ...parent.query,
        'to_email': ?toEmail,
      },
      options: Options(receiveTimeout: const Duration(seconds: 60)),
    );
    // A refusal by the mail server still answers 201, with a failed row.
    if (jsonObject(response.data)['status'] == 'failed') {
      throw const ApiException(message: 'The email could not be delivered.');
    }
  }

  /// People a manager or md may give a task to, as in the web task form.
  Future<List<({int id, String name, String role})>> users() async {
    final response = await _api.get(_users, queryParameters: {'limit': 500});
    return jsonRows(
      jsonObject(response.data)['items'],
      (user) => (
        id: user['id'] as int,
        name: (user['full_name'] ?? user['email']) as String,
        role: user['role'] as String,
      ),
    );
  }
}

final recordToolsRepositoryProvider = Provider<RecordToolsRepository>(
  (ref) => RecordToolsRepository(ref.watch(apiClientProvider)),
);

final leadFormProvider = FutureProvider.autoDispose<LeadForm>(
  (ref) => ref.watch(recordToolsRepositoryProvider).leadForm(),
);

final customFieldsProvider = FutureProvider.autoDispose
    .family<List<CustomFieldDef>, String>(
      (ref, entity) =>
          ref.watch(recordToolsRepositoryProvider).customFields(entity),
    );

final mailboxProvider = FutureProvider.autoDispose<Connection>(
  (ref) => ref.watch(recordToolsRepositoryProvider).mailbox(),
);

final calendarProvider = FutureProvider.autoDispose<Connection>(
  (ref) => ref.watch(recordToolsRepositoryProvider).calendar(),
);

final taskUsersProvider =
    FutureProvider.autoDispose<List<({int id, String name, String role})>>(
      (ref) => ref.watch(recordToolsRepositoryProvider).users(),
    );
