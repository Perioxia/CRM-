import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/charts.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/insights/web_paths.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

/// The web's reference notes for the signals it knows by title.
const _definitions = {
  'Liquidity Gap Projected': (
    metric: 'Projected Cashflow',
    comparison: 'End of Period vs Safety Threshold',
    threshold: '₹50k buffer',
  ),
  'Major Account Churn Signal': (
    metric: 'Engagement Score',
    comparison: 'Current Week vs Previous Week',
    threshold: '>30% drop',
  ),
  'Conversion Rate Dip': (
    metric: 'Conversion Rate %',
    comparison: 'Current vs Q3 Baseline',
    threshold: '<20%',
  ),
  'Stalled Deals in Negotiation': (
    metric: 'Days in Stage',
    comparison: 'Current avg vs Target',
    threshold: '>14 days',
  ),
  'Abnormal Discounting': (
    metric: 'Discount %',
    comparison: 'Current avg vs Historical avg',
    threshold: '>15%',
  ),
  'Lead Inflow Spike': (
    metric: 'New Leads/Day',
    comparison: 'Current vs 30-day avg',
    threshold: '>+25%',
  ),
};

Color _severity(BuildContext context, String severity) => switch (severity) {
  'High' => context.desk.error,
  'Medium' => context.desk.warning,
  _ => context.desk.info,
};

/// How the latest day compares with the one before it.
({String direction, String summary}) _movement(
  BuildContext context,
  List<({String day, int value})> trend,
) {
  if (trend.length < 2) {
    return (
      direction: 'Stable',
      summary: context.t('System parameters stabilized.'),
    );
  }
  final latest = trend.last.value;
  final change = latest - trend[trend.length - 2].value;
  return (
    direction: change > 0
        ? 'Worsening'
        : change < 0
        ? 'Improving'
        : 'Stable',
    summary: change > 0
        ? context.t(
            'Risk signals increased by {count} compared to yesterday.',
            {'count': change},
          )
        : change < 0
        ? context.t(
            'Risk signals decreased by {count} compared to yesterday.',
            {'count': -change},
          )
        : context.t('Risk volume remained stable at {count} signals.', {
            'count': latest,
          }),
  );
}

TrendChart _trajectory(
  BuildContext context,
  MdMonitoring data,
  double height,
) => TrendChart(
  height: height,
  labels: [for (final p in data.riskTrend) context.t(p.day)],
  series: [
    ChartSeries(context.t('Risk signals'), [
      for (final p in data.riskTrend) p.value,
    ], context.desk.accent),
  ],
);

class MdMonitoringTab extends ConsumerWidget {
  const MdMonitoringTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncView<MdMonitoring>(
    value: ref.watch(mdMonitoringProvider),
    onRetry: () => ref.invalidate(mdMonitoringProvider),
    data: (data) => RefreshIndicator(
      onRefresh: () => ref.refresh(mdMonitoringProvider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: _content(context, data),
      ),
    ),
  );

  List<Widget> _content(BuildContext context, MdMonitoring data) {
    int count(String severity) =>
        data.alerts.where((a) => a.severity == severity).length;
    final movement = _movement(context, data.riskTrend);
    return [
      KpiGrid([
        Kpi(context.t('Active Signals'), '${data.alerts.length}'),
        Kpi(
          context.t('Critical'),
          '${count('High')}',
          color: context.desk.error,
        ),
        Kpi(
          context.t('Warning'),
          '${count('Medium')}',
          color: context.desk.warning,
        ),
        Kpi(
          context.t('Direction'),
          context.t(movement.direction),
          color: switch (movement.direction) {
            'Worsening' => context.desk.error,
            'Improving' => context.desk.success,
            _ => null,
          },
        ),
      ]),
      Panel(
        title: context.t('Risk Trajectory'),
        children: [
          _trajectory(context, data, 140),
          const SizedBox(height: 8),
          Muted(movement.summary),
        ],
      ),
      SectionTitle(context.t('Alerts')),
      if (data.alerts.isEmpty) Muted(context.t('No alerts.')),
      for (final alert in data.alerts.take(7))
        AdminCard(
          onTap: () => _show(context, data, alert),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(
                          Icons.warning_amber_outlined,
                          color: _severity(context, alert.severity),
                        ),
                        Text(
                          alert.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        StatusBadge(
                          label: alert.severity,
                          color: _severity(context, alert.severity),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    switch (movement.direction) {
                      'Worsening' => Icons.trending_up,
                      'Improving' => Icons.trending_down,
                      _ => Icons.trending_flat,
                    },
                    size: 18,
                    color: switch (movement.direction) {
                      'Worsening' => context.desk.error,
                      'Improving' => context.desk.success,
                      _ => context.desk.textMuted,
                    },
                  ),
                ],
              ),
              Muted(alert.message),
              Muted('${context.t(alert.type)} · ${context.t('Today')}'),
            ],
          ),
        ),
      SectionTitle(context.t('Team status')),
      for (final team in data.teams)
        InfoRow(team.team, context.t('{count} leads', {'count': team.leads})),
      Panel(
        title: context.t('What to review next'),
        children: [
          for (final (path, label) in const [
            ('/revenue', 'Revenue'),
            ('/md-invoices', 'Invoices'),
            ('/performance', 'Sales'),
            ('/leads', 'Leads'),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.t(label)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => path == '/performance'
                  ? DefaultTabController.of(context).animateTo(0)
                  : openPath(context, path),
            ),
        ],
      ),
      SectionTitle(context.t('Insights')),
      for (final note in data.notes.take(3))
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusBadge(
                label: note.tag,
                color: switch (note.tag) {
                  'RISK' => context.desk.error,
                  'FINANCE' => context.desk.success,
                  _ => context.desk.info,
                },
              ),
              const SizedBox(height: 4),
              Text(note.title),
              Muted(note.evidence),
            ],
          ),
        ),
    ];
  }

  Future<void> _show(
    BuildContext context,
    MdMonitoring data,
    MdAlert alert,
  ) async {
    final definition = _definitions[alert.title];
    final target = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusBadge(
                label: alert.severity,
                color: _severity(sheet, alert.severity),
              ),
            ),
            const SizedBox(height: 8),
            Text(alert.title, style: Theme.of(sheet).textTheme.titleMedium),
            Muted(
              '${sheet.t(alert.type)} · ${sheet.t('Detected')} ${sheet.t('Today')}',
            ),
            const SizedBox(height: 12),
            Text(alert.message),
            const SizedBox(height: 12),
            _trajectory(sheet, data, 100),
            if (definition != null) ...[
              SectionTitle(sheet.t('Operational Definition')),
              InfoRow(sheet.t('Metric'), sheet.t(definition.metric)),
              InfoRow(sheet.t('Compared with'), sheet.t(definition.comparison)),
              InfoRow(
                sheet.t('Alert threshold'),
                sheet.t(definition.threshold),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final (path, label) in const [
                  ('/revenue', 'Revenue'),
                  ('/dashboard', 'Dashboard'),
                  ('/md-points', 'Points / Incentives'),
                  ('/performance', 'Sales'),
                ])
                  ActionChip(
                    label: Text(sheet.t(label)),
                    onPressed: () => Navigator.pop(sheet, path),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (target == null || !context.mounted) return;
    if (target == '/performance') {
      DefaultTabController.of(context).animateTo(0);
    } else {
      openPath(context, target);
    }
  }
}
