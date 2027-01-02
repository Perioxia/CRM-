import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/data/models/telephony.dart';

final telephonyRepositoryProvider = Provider<TelephonyRepository>(
  (ref) => TelephonyRepository(ref.watch(apiClientProvider)),
);

const _connection = '/api/telephony/connection';
const _me = '/api/telephony/me';

class TelephonyRepository {
  TelephonyRepository(this._api);

  final ApiClient _api;

  Future<TelephonyConnection> connection() async =>
      TelephonyConnection.fromJson(
        jsonObject((await _api.get<dynamic>(_connection)).data),
      );

  Future<TelephonyConnection> saveConnection(Map<String, dynamic> body) async =>
      TelephonyConnection.fromJson(
        jsonObject((await _api.put<dynamic>(_connection, data: body)).data),
      );

  Future<MyTelephony> me() async =>
      MyTelephony.fromJson(jsonObject((await _api.get<dynamic>(_me)).data));

  Future<MyTelephony> saveMe({
    required String twilioPhoneNumber,
    required bool ringMobile,
  }) async => MyTelephony.fromJson(
    jsonObject(
      (await _api.put<dynamic>(
        _me,
        data: {
          'twilio_phone_number': twilioPhoneNumber,
          'twilio_ring_mobile': ringMobile,
        },
      )).data,
    ),
  );

  /// Short-lived Voice access token. Never logged or stored.
  Future<String> voiceToken() async =>
      jsonObject(
            (await _api.post<dynamic>('/api/telephony/twilio/token')).data,
          )['token']
          as String;

  Future<StartedCall> startCall({
    int? leadId,
    int? clientId,
    int? dealId,
    required String toPhone,
  }) async {
    final data = jsonObject(
      (await _api.post<dynamic>(
        '/api/telephony/twilio/calls',
        data: {
          'lead_id': ?leadId,
          'client_id': ?clientId,
          'deal_id': ?dealId,
          'to_phone': toPhone,
        },
      )).data,
    );
    return (
      id: data['id'] as int,
      dialTo: (data['to_e164'] ?? data['to_phone']) as String,
    );
  }
}
