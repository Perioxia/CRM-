import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/user.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/chat/chat_providers.dart';
import 'package:perioxia_crm/features/modules/presentation/custom_modules_section.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';
import 'package:perioxia_crm/features/notifications/providers/notifications_provider.dart';
import 'package:perioxia_crm/features/shell/shell_status.dart';
import 'package:perioxia_crm/features/team/team_switcher.dart';

/// Checks `GET /api/chat/status` so More hides `/chat` only when the server
/// explicitly returns `enabled: false`. Loading and errors stay visible.
final chatEnabledProvider = FutureProvider.autoDispose<bool>((ref) async {
  final response = await ref
      .watch(apiClientProvider)
      .get<dynamic>('/api/chat/status');
  final data = response.data;
  if (data is Map<String, dynamic> && data['enabled'] is bool) {
    return data['enabled'] as bool;
  }
  return true;
});

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final role = appRoleOf(user);
    final unread = ref
        .watch(unreadCountProvider)
        .when(data: (count) => count, loading: () => 0, error: (_, _) => 0);
    final chatEnabled = canAccess('/chat', role)
        ? ref
              .watch(chatEnabledProvider)
              .when(
                data: (enabled) => enabled,
                loading: () => true,
                error: (_, _) => true,
              )
        : false;
    final chat = chatEnabled ? ref.watch(chatUnreadProvider) : 0;
    final counts = ref
        .watch(navBadgesProvider)
        .when(
          data: (value) => value,
          loading: () => const <String, int>{},
          error: (_, _) => const <String, int>{},
        );
    final badges = {'/notifications': unread, '/chat': chat, ...counts};

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('More')),
        // Sales and managers get the switcher above the navigation bar.
        actions: [
          if (role == AppRole.md || role == AppRole.admin) const TeamSwitcher(),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user != null) _UserCard(user: user),
          for (final section in menuSections(role))
            if (section.items
                .where((item) => item.path != '/chat' || chatEnabled)
                .toList()
                case final items when items.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 20, 4, 4),
                child: Text(
                  context.t(section.title),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.desk.textMuted,
                  ),
                ),
              ),
              for (final item in items)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(item.icon, size: 22),
                  title: Text(context.t(item.label)),
                  trailing: (badges[item.path] ?? 0) > 0
                      ? Badge(
                          label: Text('${badges[item.path]}'),
                          backgroundColor: context.desk.error,
                          textColor: context.desk.textInverse,
                        )
                      : Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: context.desk.textMuted,
                        ),
                  onTap: () => context.push(item.path),
                ),
            ],
          if (canAccess('/modules', role)) const CustomModulesSection(),
          const SizedBox(height: 20),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(Icons.logout, size: 22, color: context.desk.error),
            title: Text(
              context.t('Sign Out'),
              style: TextStyle(color: context.desk.error),
            ),
            onTap: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
    );
  }
}

String _roleLabel(String role) => switch (role) {
  'md' => 'Managing Director',
  'purchase' => 'Purchase',
  'manager' => 'Manager',
  'admin' => 'Admin',
  'sales' => 'Sales',
  _ => role,
};

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(
          backgroundColor: context.desk.accentSubtle,
          foregroundColor: context.desk.accent,
          child: Text(
            user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : '?',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        title: Text(user.fullName, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${user.email}\n${context.t(_roleLabel(user.role))}',
          style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
        ),
        isThreeLine: true,
        onTap: () => context.push('/profile'),
      ),
    );
  }
}
