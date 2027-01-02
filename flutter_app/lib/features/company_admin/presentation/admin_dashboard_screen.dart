import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

/// The web paths the server puts in the dashboard, as this app's routes.
const _appRoutes = {
  '/admin/users': '/admin-users',
  '/admin/teams': '/admin-teams',
  '/admin/teams-hierarchy': '/admin-teams',
  '/admin/approvals': '/admin-approvals',
  '/admin/hierarchy': '/admin-hierarchy',
  '/admin/audit': '/admin-audit-log',
  '/admin/settings': '/admin-settings',
};

Color _actionDotColor(BuildContext context, String title) {
  final lower = title.toLowerCase();
  if (lower.contains('invite')) return context.desk.info;
  if (lower.contains('reassign')) return context.desk.warning;
  return context.desk.error;
}

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Admin')),
        actions: [
          IconButton(
            tooltip: context.t('Notifications'),
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      body: AsyncView<AdminDashboard>(
        value: ref.watch(companyAdminDashboardProvider),
        onRetry: () => ref.invalidate(companyAdminDashboardProvider),
        data: (dashboard) => RefreshIndicator(
          onRefresh: () => ref.refresh(companyAdminDashboardProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              StatGrid(
                [
                  for (final stat in dashboard.stats)
                    (context.t(stat.label), stat.value),
                ],
                onTap: (index) {
                  final path = _appRoutes[dashboard.stats[index].route];
                  if (path != null) context.go(path);
                },
              ),
              SectionTitle(context.t('Action Required')),
              if (dashboard.actions.isEmpty)
                Muted(context.t('Nothing waiting right now')),
              for (final action in dashboard.actions)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _actionDotColor(context, action.title),
                    ),
                  ),
                  title: Text(context.t(action.title)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      context.go(_appRoutes[action.link] ?? action.link),
                ),
              SectionTitle(context.t('Shortcuts')),
              Wrap(
                spacing: 8,
                children: [
                  for (final (path, label, icon) in const [
                    ('/admin-users', 'Staff', Icons.people_outline),
                    ('/admin-teams', 'Teams', Icons.groups_outlined),
                    (
                      '/admin-approvals',
                      'Approvals',
                      Icons.how_to_reg_outlined,
                    ),
                  ])
                    ActionChip(
                      avatar: Icon(icon, size: 18),
                      label: Text(context.t(label)),
                      onPressed: () => context.go(path),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 20, bottom: 8),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Text(
                      context.t('Recent activity'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    TextButton(
                      onPressed: () => context.go('/admin-audit-log'),
                      child: Text(context.t('View All')),
                    ),
                  ],
                ),
              ),
              if (dashboard.activity.isEmpty)
                Muted(context.t('No recent activity')),
              for (final entry in dashboard.activity)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${context.t(statusLabel(entry.action.replaceAll('_', ' ')))} · ${context.t(statusLabel(entry.entity))}',
                  ),
                  subtitle: Text(formatDateTime(entry.time)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
