import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/dashboard/presentation/dashboard_widgets.dart';
import 'package:perioxia_crm/features/dashboard/providers/dashboard_provider.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/sheets/create_lead_sheet.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final provider = dashboardProvider(null);
    void reload() => ref.invalidate(provider);
    ref.listen(leadsRevisionProvider, (_, _) => reload());
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Dashboard')),
        actions: [
          IconButton(
            tooltip: context.t('Notifications'),
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      body: AsyncView<DashboardData>(
        value: ref.watch(provider),
        onRetry: reload,
        data: (data) => RefreshIndicator(
          onRefresh: () async => reload(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            children: [
              if (user != null)
                MutedText(
                  context.t('Welcome, {name}', {'name': user.fullName}),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        showSheet(context, const CreateLeadSheet()),
                    icon: const Icon(Icons.person_add_alt_1),
                    label: Text(context.t('New Lead')),
                  ),
                  OutlinedButton(
                    onPressed: () => context.go('/leads'),
                    child: Text(context.t('View leads')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              StatGrid([
                (
                  label: 'Total Leads',
                  value: '${data.totalLeads}',
                  color: null,
                ),
                (
                  label: 'Closed Leads',
                  value: '${data.closedLeads}',
                  color: context.desk.success,
                ),
                (
                  label: 'Win rate',
                  value: '${data.conversionRate}%',
                  color: null,
                ),
                (
                  label: 'Revenue',
                  value: formatInrCompact(data.totalRevenue),
                  color: null,
                ),
              ]),
              const SizedBox(height: 12),
              if (data.totalRevenue > 0) _revenue(context, data),
              SectionCard(
                title: 'Needs attention',
                action: TextButton(
                  onPressed: () => context.push('/tasks'),
                  child: Text(context.t('All tasks')),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (data.priorityTasks.isEmpty)
                      MutedText(context.t('No overdue or due-today tasks.')),
                    for (final task in data.priorityTasks)
                      PriorityTaskRow(
                        task: task,
                        onTap: () => context.push('/tasks'),
                      ),
                  ],
                ),
              ),
              SectionCard(
                title: 'Leads by Status',
                child: Breakdown(
                  slices: data.leadsByStatus,
                  total: data.totalLeads,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _revenue(BuildContext context, DashboardData data) => SectionCard(
    title: 'Revenue',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(formatInr(data.totalRevenue)),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (data.paidRevenue / data.totalRevenue).clamp(0, 1).toDouble(),
          minHeight: 8,
          color: context.desk.success,
          backgroundColor: context.desk.warning.withValues(alpha: 0.3),
        ),
        const SizedBox(height: 8),
        MutedText('${context.t('Paid')} ${formatInr(data.paidRevenue)}'),
        MutedText(
          '${context.t('Outstanding')} ${formatInr(data.outstandingRevenue)}',
        ),
      ],
    ),
  );
}
