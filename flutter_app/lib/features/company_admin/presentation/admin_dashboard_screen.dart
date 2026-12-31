import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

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
              StatGrid([
                for (final stat in dashboard.stats)
                  (context.t(stat.label), stat.value),
              ]),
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
              if (dashboard.activity.isNotEmpty) ...[
                SectionTitle(context.t('Recent activity')),
                for (final entry in dashboard.activity)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${context.t(statusLabel(entry.action.replaceAll('_', ' ')))} · ${context.t(statusLabel(entry.entity))}',
                    ),
                    subtitle: Text(formatDateTime(entry.time)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
