import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/activity.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  return ActivityRepository(ref.watch(apiClientProvider));
});

/// The record an activity belongs to.
class ActivityParent {
  const ActivityParent.lead(this.id) : type = 'lead';
  const ActivityParent.client(this.id) : type = 'client';
  const ActivityParent.deal(this.id) : type = 'deal';

  final String type;
  final int id;

  Map<String, dynamic> get query => {'${type}_id': id};

  @override
  bool operator ==(Object other) =>
      other is ActivityParent && other.type == type && other.id == id;

  @override
  int get hashCode => Object.hash(type, id);
}

typedef ActivityPage<T> = ({List<T> items, int total});

class ActivityRepository {
  final ApiClient _api;

  ActivityRepository(this._api);

  static const _calls = '/api/calls';
  static const _emails = '/api/emails';

  Future<ActivityPage<T>> _page<T>(
    String path,
    T Function(Map<String, dynamic>) parse,
    Map<String, dynamic> query,
  ) async {
    final response = await _api.get(path, queryParameters: query);
    final body = jsonObject(response.data);
    return (items: jsonRows(body['items'], parse), total: body['total'] as int);
  }

  Future<ActivityPage<TimelineEntry>> timeline(
    ActivityParent parent,
    int skip,
    int limit,
  ) => _page(
    ApiEndpoints.timeline(parent.type, parent.id),
    TimelineEntry.fromJson,
    {'skip': skip, 'limit': limit},
  );

  Future<ActivityPage<Meeting>> meetings(
    ActivityParent parent,
    int skip,
    int limit,
  ) => _page(ApiEndpoints.meetings, Meeting.fromJson, {
    ...parent.query,
    'skip': skip,
    'limit': limit,
  });

  Future<ActivityPage<CallEntry>> calls(
    ActivityParent parent,
    int skip,
    int limit,
  ) => _page(_calls, CallEntry.fromJson, {
    ...parent.query,
    'skip': skip,
    'limit': limit,
  });

  /// The server returns the latest 100 and takes no page parameters.
  Future<List<EmailEntry>> emails(ActivityParent parent) async =>
      (await _page(_emails, EmailEntry.fromJson, parent.query)).items;

  /// Like [emails]. [sessionOpen] is WhatsApp's 24-hour reply window.
  Future<({List<WhatsAppEntry> items, bool sessionOpen})> whatsApp(
    ActivityParent parent,
  ) async {
    final response = await _api.get(
      ApiEndpoints.whatsappMessages,
      queryParameters: parent.query,
    );
    final body = jsonObject(response.data);
    return (
      items: jsonRows(body['items'], WhatsAppEntry.fromJson),
      sessionOpen: body['session_open'] as bool,
    );
  }

  Future<void> logCall(
    ActivityParent parent, {
    required String direction,
    int? durationSeconds,
    String? outcome,
    String? notes,
  }) => _api.post(
    _calls,
    data: {
      'direction': direction,
      'duration_seconds': ?durationSeconds,
      'outcome': ?outcome,
      'notes': ?notes,
      ...parent.query,
    },
  );

  Future<void> scheduleMeeting(
    ActivityParent parent, {
    required String subject,
    required DateTime startsAt,
    String? location,
  }) => _api.post(
    ApiEndpoints.meetings,
    data: {
      'subject': subject,
      'starts_at': startsAt.toUtc().toIso8601String(),
      'location': ?location,
      ...parent.query,
    },
  );
}
