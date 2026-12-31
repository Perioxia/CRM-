import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/notification.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(ref.watch(apiClientProvider));
});

class NotificationRepository {
  final ApiClient _api;

  NotificationRepository(this._api);

  Future<({List<AppNotification> notifications, int unreadCount, int total})>
  getNotifications({int skip = 0, int limit = 30}) async {
    final response = await _api.get<dynamic>(
      ApiEndpoints.notifications,
      queryParameters: {'skip': skip, 'limit': limit},
    );
    final data = response.data as Map<String, dynamic>;
    return (
      notifications: [
        for (final item in data['notifications'] as List)
          AppNotification.fromJson(item as Map<String, dynamic>),
      ],
      unreadCount: data['unread_count'] as int,
      total: data['total'] as int,
    );
  }

  Future<void> markRead(int id) async {
    await _api.post<dynamic>(ApiEndpoints.markRead(id));
  }

  Future<void> markAllRead() async {
    await _api.post<dynamic>(ApiEndpoints.markAllRead);
  }
}
