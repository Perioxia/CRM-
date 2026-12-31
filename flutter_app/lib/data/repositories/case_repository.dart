import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

const _cases = '/api/cases';

const caseStatuses = ['open', 'pending', 'closed'];

class SupportCase {
  const SupportCase({
    required this.id,
    required this.subject,
    required this.body,
    required this.status,
    required this.source,
    this.clientId,
    this.requesterName,
    this.requesterEmail,
    this.createdAt,
  });

  final int id;
  final String subject;
  final String body;
  final String status;

  /// `crm` or `web`.
  final String source;
  final int? clientId;
  final String? requesterName;
  final String? requesterEmail;
  final DateTime? createdAt;

  factory SupportCase.fromJson(Map<String, dynamic> json) => SupportCase(
    id: json['id'] as int,
    subject: json['subject'] as String,
    body: json['body'] as String,
    status: json['status'] as String,
    source: json['source'] as String,
    clientId: json['client_id'] as int?,
    requesterName: json['requester_name'] as String?,
    requesterEmail: json['requester_email'] as String?,
    createdAt: parseApiDate(json['created_at']),
  );
}

/// The public "web-to-case" form.
class CaseForm {
  const CaseForm({required this.isActive, required this.publicPath});

  final bool isActive;
  final String publicPath;

  factory CaseForm.fromJson(Map<String, dynamic> json) => CaseForm(
    isActive: json['is_active'] as bool,
    publicPath: json['public_path'] as String,
  );
}

class CaseRepository {
  CaseRepository(this._api);

  final ApiClient _api;

  Future<List<SupportCase>> list({int? clientId}) async {
    final response = await _api.get(
      _cases,
      queryParameters: {'client_id': ?clientId},
    );
    return jsonRows(jsonObject(response.data)['items'], SupportCase.fromJson);
  }

  Future<void> create({
    required String subject,
    required String body,
    int? clientId,
  }) => _api.post(
    _cases,
    data: {'subject': subject, 'body': body, 'client_id': ?clientId},
  );

  Future<void> setStatus(int id, String status) =>
      _api.patch('$_cases/$id', data: {'status': status});

  Future<void> delete(int id) => _api.delete('$_cases/$id');

  Future<CaseForm> form() async {
    final response = await _api.get('$_cases/form');
    return CaseForm.fromJson(jsonObject(response.data));
  }

  Future<void> setFormActive(bool active) =>
      _api.patch('$_cases/form', data: {'is_active': active});
}

final caseRepositoryProvider = Provider<CaseRepository>(
  (ref) => CaseRepository(ref.watch(apiClientProvider)),
);

/// All cases, or those of one client.
final casesProvider = FutureProvider.autoDispose
    .family<List<SupportCase>, int?>(
      (ref, clientId) =>
          ref.watch(caseRepositoryProvider).list(clientId: clientId),
    );

final caseFormProvider = FutureProvider.autoDispose<CaseForm>(
  (ref) => ref.watch(caseRepositoryProvider).form(),
);
