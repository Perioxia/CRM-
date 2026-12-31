import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/repositories/notification_repository.dart';

/// Unread notifications, for the badge on the More tab.
final unreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final repo = ref.watch(notificationRepositoryProvider);
  final result = await repo.getNotifications(limit: 1);
  return result.unreadCount;
});
