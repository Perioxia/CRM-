import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/notification.dart';
import 'package:perioxia_crm/data/repositories/notification_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/notifications/notification_link.dart';
import 'package:perioxia_crm/features/notifications/providers/notifications_provider.dart';
import 'package:perioxia_crm/shared/widgets/live_refresh.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  late final _list = PagedListController<AppNotification>((skip, limit) async {
    final page = await ref
        .read(notificationRepositoryProvider)
        .getNotifications(skip: skip, limit: limit);
    return (items: page.notifications, total: page.total);
  });

  /// Marked read here but not yet reloaded, so later pages stay in place.
  final _read = <int>{};

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  Future<void> _refresh() {
    ref.invalidate(unreadCountProvider);
    return _list.refresh();
  }

  Future<void> _open(AppNotification item) async {
    final path = appPathForWebLink(
      item.link,
      appRoleOf(ref.read(authProvider).user),
    );
    if (!item.isRead && !_read.contains(item.id)) {
      final marked = await runWrite(
        context,
        () => ref.read(notificationRepositoryProvider).markRead(item.id),
      );
      if (marked && mounted) {
        setState(() => _read.add(item.id));
        ref.invalidate(unreadCountProvider);
      }
    }
    if (path != null && mounted) await context.push(path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Notifications')),
        actions: [
          WriteBuilder(
            builder: (context, run) => IconButton(
              tooltip: context.t('Mark all read'),
              onPressed: run == null
                  ? null
                  : () => run(
                      () => ref
                          .read(notificationRepositoryProvider)
                          .markAllRead(),
                      onSuccess: _refresh,
                    ),
              icon: const Icon(Icons.done_all),
            ),
          ),
          IconButton(
            tooltip: context.t('Notification categories'),
            onPressed: () => context.push('/settings/notification-preferences'),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: LiveRefresh(
        onRefresh: () {
          if (!_list.isLoading && _list.items.length <= _list.pageSize) {
            _list.refresh();
          }
        },
        child: PagedListView<AppNotification>(
          controller: _list,
          emptyTitle: 'No notifications',
          emptySubtitle: "You're all caught up!",
          emptyIcon: Icons.notifications_none,
          itemBuilder: (context, item) =>
              _tile(context, item, item.isRead || _read.contains(item.id)),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, AppNotification item, bool read) {
    final tone = switch (item.type) {
      'success' => context.desk.success,
      'warning' => context.desk.warning,
      'error' => context.desk.error,
      _ => context.desk.accent,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: read ? context.desk.surface : context.desk.accentSubtle,
      child: ListTile(
        onTap: () => _open(item),
        leading: Icon(
          read ? Icons.notifications_outlined : Icons.notifications_active,
          color: read ? context.desk.textMuted : tone,
          semanticLabel: read ? null : context.t('Unread'),
        ),
        title: Text(
          item.title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: read ? FontWeight.w400 : FontWeight.w700,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.message != null) Text(item.message!),
            Text(
              formatDateTime(item.createdAt),
              style: TextStyle(fontSize: 11, color: context.desk.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
