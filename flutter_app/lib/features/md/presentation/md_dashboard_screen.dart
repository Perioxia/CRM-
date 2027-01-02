import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/charts.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/onboarding_checklist.dart';
import 'package:perioxia_crm/features/insights/web_paths.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class MdDashboardScreen extends ConsumerWidget {
  const MdDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(
      leadsRevisionProvider,
      (_, _) => ref.invalidate(mdDashboardProvider),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Executive Dashboard')),
        actions: [
          IconButton(
            tooltip: context.t('Employee Lookup'),
            icon: const Icon(Icons.person_search_outlined),
            onPressed: () => context.push('/employee-lookup'),
          ),
          IconButton(
            tooltip: context.t('Notifications'),
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      body: AsyncView<MdDashboard>(
        value: ref.watch(mdDashboardProvider),
        onRetry: () => ref.invalidate(mdDashboardProvider),
        data: (dashboard) => RefreshIndicator(
          onRefresh: () => ref.refresh(mdDashboardProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: _content(context, dashboard),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, MdDashboard dashboard) {
    VoidCallback? opener(String webPath) {
      final path = appPathFor(webPath);
      return path == null ? null : () => openPath(context, path);
    }

    return [
      const OnboardingChecklist(),
      KpiGrid([
        for (final kpi in dashboard.kpis)
          Kpi(
            context.t(kpi.label),
            rupeeText(kpi.value),
            onTap: opener(kpi.route),
          ),
      ]),
      Panel(
        title: context.t('Sales momentum'),
        link: context.t('View analytics'),
        onLink: () => openPath(context, '/performance'),
        children: [
          TrendChart(
            labels: [for (final d in dashboard.momentum) context.t(d.day)],
            series: [
              ChartSeries(
                context.t('Revenue'),
                [for (final d in dashboard.momentum) d.revenue],
                context.desk.accent,
                money: true,
              ),
              ChartSeries(context.t('New Leads'), [
                for (final d in dashboard.momentum) d.leads,
              ], context.desk.success),
            ],
          ),
          for (final outcome in dashboard.outcomes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.t(outcome.stage),
                      style: TextStyle(color: context.desk.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${outcome.count}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: switch (outcome.stage.toLowerCase()) {
                        'converted' ||
                        'won' ||
                        'closed' ||
                        'client' => context.desk.success,
                        _ => context.desk.accent,
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      Panel(
        title: context.t('Lead pipeline'),
        link: context.t('Open funnel'),
        onLink: () => openPath(context, '/leads'),
        children: [
          ColumnsChart(
            labels: [for (final s in dashboard.stages) context.t(s.stage)],
            values: [for (final s in dashboard.stages) s.count],
          ),
          for (final stage in dashboard.stages)
            InfoRow(context.t(stage.stage), '${stage.count}'),
        ],
      ),
      Panel(
        title: context.t('Client retention'),
        link: context.t('Clients'),
        onLink: () => openPath(context, '/clients'),
        children: [
          TrendChart(
            step: true,
            height: 140,
            labels: [
              for (final g in dashboard.clientGrowth) context.t(g.month),
            ],
            series: [
              ChartSeries(context.t('Clients'), [
                for (final g in dashboard.clientGrowth) g.clients,
              ], context.desk.success),
            ],
          ),
          InfoRow(context.t('Total Active'), '${dashboard.activeClients}'),
          InfoRow(context.t('Stalled leads at risk'), '${dashboard.atRisk}'),
        ],
      ),
      Panel(
        title: context.t('Invoices'),
        link: context.t('View invoices'),
        onLink: () => openPath(context, '/md-invoices'),
        children: [
          DonutChart([
            for (final health in dashboard.invoiceHealth)
              (
                label: context.t(health.name),
                value: health.count,
                color: switch (health.name) {
                  'Paid' => context.desk.success,
                  'Pending' => context.desk.warning,
                  _ => context.desk.error,
                },
              ),
          ]),
        ],
      ),
      Panel(
        title: context.t('Trend watch'),
        link: context.t('Sales'),
        onLink: () => openPath(context, '/performance'),
        children: [
          for (final trend in dashboard.trends)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(context.t(trend.name))),
                  Icon(
                    trendIcon(trend.trend),
                    size: 16,
                    color: trendColor(context, trend.trend),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    trend.delta,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: trendColor(context, trend.trend),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      SectionTitle(context.t('Needs attention')),
      for (final item in dashboard.brief)
        AdminCard(
          onTap: opener(item.link),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t(item.title),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Muted(item.summary),
            ],
          ),
        ),
    ];
  }
}
