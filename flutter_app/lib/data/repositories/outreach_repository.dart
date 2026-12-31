import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/outreach.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

final outreachRepositoryProvider = Provider<OutreachRepository>(
  (ref) => OutreachRepository(ref.watch(apiClientProvider)),
);

/// Sends and syncs run inside the request, one message or row at a time.
final _slow = Options(receiveTimeout: const Duration(minutes: 3));

typedef Host = ({int id, String name});

class OutreachRepository {
  OutreachRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> _get(String path) async =>
      jsonObject((await _api.get<dynamic>(path)).data);

  Future<Map<String, dynamic>> _post(String path, [Object? body]) async =>
      jsonObject((await _api.post<dynamic>(path, data: body)).data);

  Future<Map<String, dynamic>> _postSlow(String path, [Object? body]) async =>
      jsonObject(
        (await _api.post<dynamic>(path, data: body, options: _slow)).data,
      );

  Future<List<T>> _items<T>(
    String path,
    T Function(Map<String, dynamic>) parse,
  ) async => jsonRows((await _get(path))['items'], parse);

  Future<List<Campaign>> campaigns() =>
      _items('/api/campaigns', Campaign.fromJson);

  Future<Campaign> campaign(int id) async =>
      Campaign.detail(await _get('/api/campaigns/$id'));

  Future<int> createCampaign(Map<String, dynamic> body) async =>
      (await _post('/api/campaigns', body))['id'] as int;

  Future<SendTotals> sendCampaign(int id) async =>
      sendTotals(await _postSlow('/api/campaigns/$id/send'));

  Future<void> deleteCampaign(int id) => _api.delete('/api/campaigns/$id');

  Future<MassEmail> massEmail() async {
    final data = await _get('/api/mass-email');
    return (
      remainingToday: data['remaining_today'] as int,
      blasts: jsonRows(data['items'], Blast.fromJson),
    );
  }

  Future<SendTotals> sendMassEmail(Map<String, dynamic> body) async =>
      sendTotals(await _postSlow('/api/mass-email', body));

  Future<List<EmailTemplate>> emailTemplates() =>
      _items('/api/email-templates', EmailTemplate.fromJson);

  Future<void> createEmailTemplate(Map<String, dynamic> body) =>
      _api.post('/api/email-templates', data: body);

  Future<void> deleteEmailTemplate(int id) =>
      _api.delete('/api/email-templates/$id');

  Future<Connection> mailbox() async =>
      Connection.fromJson(await _get('/api/mailbox'));

  Future<void> disconnectMailbox() => _api.delete('/api/mailbox');

  Future<int> syncMailbox() async =>
      (await _postSlow('/api/mailbox/sync'))['imported'] as int;

  Future<Connection> calendar() async =>
      Connection.fromJson(await _get('/api/calendar'));

  Future<void> disconnectCalendar() => _api.delete('/api/calendar');

  Future<({int created, int updated})> pullCalendar() async {
    final data = await _postSlow('/api/calendar/sync');
    return (created: data['created'] as int, updated: data['updated'] as int);
  }

  /// The provider's consent page. The endpoint answers with a redirect; it is
  /// read here, with the app's token, and opened in the browser, where the
  /// signed `state` carries who is connecting.
  Future<Uri> consentUrl(String kind, String provider) async {
    final response = await _api.dio.get<dynamic>(
      '/api/$kind/oauth/$provider/start',
      options: Options(
        followRedirects: false,
        validateStatus: (status) => status == 302,
      ),
    );
    return Uri.parse(response.headers.value('location')!);
  }

  Future<Booking> booking() async =>
      Booking.fromJson(await _get('/api/meetings/booking'));

  Future<Booking> saveBooking({
    required String? slug,
    required int? hostUserId,
  }) async => Booking.fromJson(
    jsonObject(
      (await _api.patch<dynamic>(
        '/api/meetings/booking',
        data: {'slug': slug, 'host_user_id': hostUserId},
      )).data,
    ),
  );

  Future<List<Host>> hosts() => _items(
    '/api/users',
    (row) => (id: row['id'] as int, name: row['full_name'] as String),
  );

  Future<LeadSheet> leadSheet() async =>
      LeadSheet.fromJson(await _get('/api/import/sheets'));

  Future<LeadSheet> saveLeadSheet(String url) async => LeadSheet.fromJson(
    jsonObject(
      (await _api.put<dynamic>('/api/import/sheets', data: {'url': url})).data,
    ),
  );

  Future<void> syncLeadSheet() => _postSlow('/api/import/sheets/sync');

  Future<WhatsAppConnection> whatsAppConnection() async =>
      WhatsAppConnection.fromJson(await _get('/api/whatsapp/connection'));

  Future<WhatsAppConnection> saveWhatsAppConnection(
    Map<String, dynamic> body,
  ) async => WhatsAppConnection.fromJson(
    jsonObject(
      (await _api.put<dynamic>('/api/whatsapp/connection', data: body)).data,
    ),
  );

  Future<List<WhatsAppProviderTemplate>> whatsAppTemplates() =>
      _items('/api/whatsapp/templates', WhatsAppProviderTemplate.fromJson);

  Future<void> createWhatsAppTemplate(Map<String, dynamic> body) =>
      _api.post('/api/whatsapp/templates', data: body);

  Future<void> deleteWhatsAppTemplate(int id) =>
      _api.delete('/api/whatsapp/templates/$id');
}
