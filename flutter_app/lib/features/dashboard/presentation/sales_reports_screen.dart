import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/dashboard/presentation/dashboard_widgets.dart';
import 'package:perioxia_crm/features/dashboard/providers/dashboard_provider.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

/// The web's `/sales/reports`, which is also its manager reports page.
class SalesReportsScreen extends ConsumerStatefulWidget {
  const SalesReportsScreen({
    super.key,
    this.title = 'Reports',
    this.extra,
    this.onRefresh,
  });

  /// English source string.
  final String title;

  /// Shown under the figures.
  final Widget? extra;

  /// Reloads what [extra] shows.
  final VoidCallback? onRefresh;

  @override
  ConsumerState<SalesReportsScreen> createState() => _SalesReportsScreenState();
}

class _SalesReportsScreenState extends ConsumerState<SalesReportsScreen> {
  String _period = 'all';

  @override
  Widget build(BuildContext context) {
    final provider = dashboardProvider(_period == 'all' ? null : _period);
    void reload() {
      ref.invalidate(provider);
      widget.onRefresh?.call();
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.t(widget.title))),
      body: Column(
        children: [
          const SizedBox(height: 4),
          ChipBar<String>(
            options: const [
              ('week', '7 Days'),
              ('month', '30 Days'),
              ('year', '1 Year'),
              ('all', 'All Time'),
            ],
            selected: _period,
            onSelected: (value) => setState(() => _period = value),
          ),
          Expanded(
            child: AsyncView<DashboardData>(
              value: ref.watch(provider),
              onRetry: reload,
              data: (data) => RefreshIndicator(
                onRefresh: () async => reload(),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  children: [..._sections(context, data), ?widget.extra],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _sections(BuildContext context, DashboardData data) {
    Stat count(String label, int value) =>
        (label: label, value: '$value', color: null);
    Stat money(String label, num value) =>
        (label: label, value: formatInrCompact(value), color: null);
    Widget heading(String title) => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Text(
        context.t(title),
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
    return [
      heading('Leads'),
      StatGrid([
        count('Total', data.totalLeads),
        count('Active', data.activeLeads),
        count('Client', data.closedLeads),
        count('Lost', data.lostLeads),
        count('Stalled', data.stalledLeads),
        (label: 'Win rate', value: '${data.conversionRate}%', color: null),
      ], subtitles: const {
        'Active': 'In pipeline',
        'Stalled': 'No activity 14d+',
      }),
      heading('Revenue'),
      StatGrid([
        money('Total', data.totalRevenue),
        money('Paid', data.paidRevenue),
        money('Outstanding', data.outstandingRevenue),
        count('My orders', data.myOrders),
      ]),
      if (data.myRevenue > 0)
        MutedText('${context.t('My orders')}: ${formatInr(data.myRevenue)}'),
      heading('Tasks'),
      StatGrid([
        count('Completed', data.tasksCompleted),
        count('In Progress', data.tasksInProgress),
        (
          label: 'Overdue',
          value: '${data.tasksOverdue}',
          color: context.desk.error,
        ),
        count('New leads this week', data.newLeadsThisWeek),
        count('Tasks done this week', data.tasksDoneThisWeek),
      ]),
      const SizedBox(height: 12),
      SectionCard(
        title: 'Pipeline',
        action: MutedText(
          context.t('{count} total', {'count': data.totalLeads}),
        ),
        child: Breakdown(slices: data.leadsByStatus, total: data.totalLeads),
      ),
      SectionCard(
        title: 'Sources',
        child: Breakdown(slices: data.leadsBySource, total: data.totalLeads),
      ),
      if (data.priorityTasks.isNotEmpty)
        SectionCard(
          title: 'Priority Tasks',
          child: Column(
            children: [
              for (final task in data.priorityTasks)
                PriorityTaskRow(
                  task: task,
                  onTap: () => context.push('/tasks'),
                ),
            ],
          ),
        ),
    ];
  }
}
