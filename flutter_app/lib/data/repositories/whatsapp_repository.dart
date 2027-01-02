import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/whatsapp_thread.dart';

final whatsAppRepositoryProvider = Provider<WhatsAppRepository>((ref) {
  return WhatsAppRepository(ref.watch(apiClientProvider));
});

const _templates = '/api/whatsapp/templates';
const _templateSend = '/api/whatsapp/send';

class WhatsAppRepository {
  final ApiClient _api;

  WhatsAppRepository(this._api);

  Future<({List<WhatsAppThread> items, int total})> threads({
    required bool unanswered,
    int skip = 0,
    int limit = 30,
  }) async {
    final response = await _api.get<dynamic>(
      ApiEndpoints.whatsappThreads,
      queryParameters: {'unanswered': unanswered, 'skip': skip, 'limit': limit},
    );
    final data = response.data as Map<String, dynamic>;
    return (
      items: [
        for (final item in data['items'] as List)
          WhatsAppThread.fromJson(item as Map<String, dynamic>),
      ],
      total: data['total'] as int,
    );
  }

  Future<WhatsAppThreadMessages> messages({int? leadId, int? clientId}) async {
    final response = await _api.get<dynamic>(
      ApiEndpoints.whatsappMessages,
      queryParameters: {'lead_id': ?leadId, 'client_id': ?clientId},
    );
    return WhatsAppThreadMessages.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  Future<List<WhatsAppTemplate>> templates() async {
    final response = await _api.get<dynamic>(_templates);
    final data = response.data as Map<String, dynamic>;
    return [
      for (final item in data['items'] as List)
        WhatsAppTemplate.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<void> sendSession({
    required String body,
    int? leadId,
    int? clientId,
  }) async {
    final response = await _api.post<dynamic>(
      ApiEndpoints.whatsappSessionSend,
      data: {'body': body, 'lead_id': ?leadId, 'client_id': ?clientId},
    );
    _checkDelivery(response.data);
  }

  Future<void> sendMedia({
    required String name,
    required Uint8List bytes,
    required String caption,
    int? leadId,
    int? clientId,
  }) async {
    final response = await _api.post<dynamic>(
      '/api/whatsapp/media',
      data: FormData.fromMap({
        'lead_id': ?leadId,
        'client_id': ?clientId,
        'caption': caption,
        'file': MultipartFile.fromBytes(bytes, filename: name),
      }),
    );
    _checkDelivery(response.data);
  }

  /// Answers how many inbound messages became read.
  Future<int> markRead({int? leadId, int? clientId}) async {
    final response = await _api.post<dynamic>(
      '/api/whatsapp/threads/read',
      data: {'lead_id': ?leadId, 'client_id': ?clientId},
    );
    return (response.data as Map<String, dynamic>)['read'] as int;
  }

  Future<void> sendTemplate({
    required int templateId,
    int? leadId,
    int? clientId,
  }) async {
    final response = await _api.post<dynamic>(
      _templateSend,
      data: {
        'lead_id': ?leadId,
        'client_id': ?clientId,
        'template_id': templateId,
      },
    );
    _checkDelivery(response.data);
  }

  /// A refusal by the WhatsApp provider still answers 201, with a failed row.
  void _checkDelivery(Object? data) {
    final message = WhatsAppChatMessage.fromJson(data as Map<String, dynamic>);
    if (message.failed) {
      throw ApiException(
        message: message.error ?? 'WhatsApp did not accept the message',
      );
    }
  }
}
