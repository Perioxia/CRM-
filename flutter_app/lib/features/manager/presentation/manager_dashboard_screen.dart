import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_manager.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/manager/providers/manager_dashboard_provider.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class ManagerDashboardScreen extends ConsumerWidget {
  const ManagerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Team Dashboard')),
        actions: [
          IconButton(
            tooltip: context.t('Notifications'),
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      body: AsyncView<ManagerDashboard>(
        value: ref.watch(managerDashboardProvider),
        onRetry: () => ref.invalidate(managerDashboardProvider),
        data: (dashboard) => RefreshIndicator(
          onRefresh: () => ref.refresh(managerDashboardProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              StatGrid([
                (context.t('Team leads'), '${dashboard.totalLeads}'),
                (context.t('Closed deals'), '${dashboard.closedDeals}'),
                (context.t('Win rate'), '${dashboard.conversionRate}%'),
              ]),
              SectionTitle(context.t("Invoices to this team's clients")),
              InfoRow(context.t('Invoiced'), formatInr(dashboard.invoiced)),
              InfoRow(context.t('Paid'), formatInr(dashboard.paid)),
              InfoRow(
                context.t('Outstanding'),
                formatInr(dashboard.outstanding),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.groups_2_outlined, size: 18),
                    label: Text(context.t('Team')),
                    onPressed: () => context.go('/team'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.pie_chart_outline, size: 18),
                    label: Text(context.t('Team reports')),
                    onPressed: () => context.push('/reports'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.receipt_long_outlined, size: 18),
                    label: Text(context.t('Team orders')),
                    onPressed: () => context.push('/manager-orders'),
                  ),
                ],
              ),
              SectionTitle(context.t('Sales performance')),
              if (dashboard.members.isEmpty)
                Muted(context.t('No sales executives in this team')),
              for (final member in dashboard.members)
                AdminCard(
                  onTap: () => context.push('/team/${member.id}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Muted(
                        context.t('{active} active · {converted} converted', {
                          'active': member.active,
                          'converted': member.converted,
                        }),
                      ),
                    ],
                  ),
                ),
              SectionTitle(context.t('Overdue tasks')),
              if (dashboard.overdueTasks.isEmpty)
                Muted(context.t('No overdue team tasks.')),
              for (final task in dashboard.overdueTasks)
                AdminCard(
                  onTap: () => context.go('/tasks'),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber, color: context.desk.error),
                      const SizedBox(width: 10),
                      Expanded(child: Text(task.title)),
                      const SizedBox(width: 8),
                      Muted(formatDate(task.due)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
