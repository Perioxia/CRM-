import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/dashboard/presentation/dashboard_widgets.dart';
import 'package:perioxia_crm/features/dashboard/providers/dashboard_provider.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

/// The web's `/sales/performance`, from `GET /api/leads/dashboard`.
class PerformanceScreen extends ConsumerWidget {
  const PerformanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = dashboardProvider(null);
    void reload() => ref.invalidate(provider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('My Performance'))),
      body: AsyncView<DashboardData>(
        value: ref.watch(provider),
        onRetry: reload,
        data: (data) => RefreshIndicator(
          onRefresh: () async => reload(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            children: [
              StatGrid([
                (
                  label: 'Total Leads',
                  value: '${data.totalLeads}',
                  color: null,
                ),
                (
                  label: 'Conversion Rate',
                  value: '${data.conversionRate}%',
                  color: context.desk.success,
                ),
                (
                  label: 'Revenue Sourced',
                  value: formatInr(data.myRevenue),
                  color: null,
                ),
              ]),
              const SizedBox(height: 12),
              SectionCard(
                title: 'Task Execution',
                child: Column(
                  children: [
                    _row(context, 'Completed', data.tasksCompleted),
                    _row(context, 'In Progress', data.tasksInProgress),
                    _row(
                      context,
                      'Overdue',
                      data.tasksOverdue,
                      color: context.desk.error,
                    ),
                  ],
                ),
              ),
              SectionCard(
                title: 'This Week',
                child: Column(
                  children: [
                    _row(context, 'New Leads', data.newLeadsThisWeek),
                    _row(context, 'Tasks Done', data.tasksDoneThisWeek),
                    _row(context, 'Orders Made', data.myOrders),
                  ],
                ),
              ),
              SectionCard(
                title: 'Pipeline Health',
                child: _row(context, 'Stalled Leads (14d+)', data.stalledLeads),
              ),
              Center(
                child: MutedText(
                  context.t('Snapshot as of {date}', {
                    'date': formatDate(DateTime.now()),
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, String label, int value, {Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(context.t(label))),
            Text(
              '$value',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: color),
            ),
          ],
        ),
      );
}
