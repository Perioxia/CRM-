import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_manager.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/charts.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/onboarding_checklist.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/features/manager/providers/manager_dashboard_provider.dart';
import 'package:perioxia_crm/shared/sheets/create_lead_sheet.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class ManagerDashboardScreen extends ConsumerWidget {
  const ManagerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(
      leadsRevisionProvider,
      (_, _) => ref.invalidate(managerDashboardProvider),
    );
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
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: _content(context, dashboard),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, ManagerDashboard dashboard) => [
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        FilledButton.icon(
          onPressed: () => showSheet(context, const CreateLeadSheet()),
          icon: const Icon(Icons.add),
          label: Text(context.t('Add lead')),
        ),
        OutlinedButton(
          onPressed: () => context.push('/leads'),
          child: Text(context.t('Team leads')),
        ),
      ],
    ),
    const SizedBox(height: 12),
    const OnboardingChecklist(),
    KpiGrid([
      Kpi(
        context.t('Team leads'),
        '${dashboard.totalLeads}',
        sub: context.t('Active pipeline'),
        onTap: () => context.push('/leads'),
      ),
      Kpi(
        context.t('Closed deals'),
        '${dashboard.closedDeals}',
        sub: context.t('Converted'),
        onTap: () => context.push('/deals'),
      ),
      Kpi(
        context.t('Win rate'),
        '${dashboard.conversionRate}%',
        sub: context.t('Team conversion'),
        onTap: () => context.push('/reports'),
      ),
      Kpi(
        context.t('Team revenue'),
        formatInrCompact(dashboard.invoiced),
        sub: context.t('Invoiced'),
        onTap: () => context.push('/invoices'),
      ),
    ]),
    if (dashboard.invoiced > 0)
      Panel(
        title: context.t("Invoices to this team's clients"),
        children: [
          RevenueSplitBar(
            total: dashboard.invoiced,
            paid: dashboard.paid,
            outstanding: dashboard.outstanding,
          ),
        ],
      ),
    Panel(
      title: context.t('Needs attention'),
      link: context.t('Team tasks'),
      onLink: () => context.push('/tasks'),
      children: [
        if (dashboard.overdueTasks.isEmpty)
          Muted(context.t('No overdue team tasks.')),
        for (final task in dashboard.overdueTasks)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.warning_amber, color: context.desk.error),
            title: Text(task.title),
            subtitle: Text('${context.t('Overdue')} · ${formatDate(task.due)}'),
            onTap: () => context.push('/tasks'),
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
    Panel(
      title: context.t('Quick links'),
      children: [
        for (final (path, label) in const [
          ('/leads/unassigned', 'Unassigned pool'),
          ('/team', 'Team board'),
          ('/deals', 'Deals'),
          ('/reports', 'Team reports'),
          ('/manager-orders', 'Team orders'),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t(label)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(path),
          ),
      ],
    ),
  ];
}
