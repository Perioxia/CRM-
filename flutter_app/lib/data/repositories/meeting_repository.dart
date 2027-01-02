import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/meeting_item.dart';

final meetingRepositoryProvider = Provider<MeetingRepository>((ref) {
  return MeetingRepository(ref.watch(apiClientProvider));
});

/// A lead offered when booking an appointment.
typedef LeadChoice = ({int id, String name});

class MeetingRepository {
  final ApiClient _api;

  MeetingRepository(this._api);

  Future<({List<MeetingItem> items, int total})> list({
    String? bucket,
    DateTime? from,
    DateTime? before,
    int skip = 0,
    int limit = 30,
  }) async {
    final response = await _api.get<dynamic>(
      ApiEndpoints.meetings,
      queryParameters: {
        'skip': skip,
        'limit': limit,
        'bucket': ?bucket,
        'starts_from': ?from?.toUtc().toIso8601String(),
        'starts_before': ?before?.toUtc().toIso8601String(),
      },
    );
    final data = response.data as Map<String, dynamic>;
    return (
      items: [
        for (final item in data['items'] as List)
          MeetingItem.fromJson(item as Map<String, dynamic>),
      ],
      total: data['total'] as int,
    );
  }

  Future<MeetingSummary> summary() async {
    final response = await _api.get<dynamic>(ApiEndpoints.meetingsSummary);
    return MeetingSummary.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<LeadChoice>> searchLeads(String query) async {
    final response = await _api.get<dynamic>(
      ApiEndpoints.leads,
      queryParameters: {'search': query, 'limit': 8},
    );
    final data = response.data as Map<String, dynamic>;
    return [
      for (final item in data['items'] as List)
        (
          id: (item as Map<String, dynamic>)['id'] as int,
          name: item['name'] as String,
        ),
    ];
  }

  Future<void> create({
    required String subject,
    required String startsAt,
    required int leadId,
    String? location,
  }) async {
    await _api.post<dynamic>(
      ApiEndpoints.meetings,
      data: {
        'subject': subject,
        'starts_at': startsAt,
        'location': location,
        'lead_id': leadId,
      },
    );
  }

  Future<void> setStatus(int id, String status) async {
    await _api.patch<dynamic>(
      ApiEndpoints.meetingById(id),
      data: {'status': status},
    );
  }
}
