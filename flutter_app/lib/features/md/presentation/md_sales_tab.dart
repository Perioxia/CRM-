import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/charts.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class MdSalesTab extends ConsumerStatefulWidget {
  const MdSalesTab({super.key});

  @override
  ConsumerState<MdSalesTab> createState() => _MdSalesTabState();
}

class _MdSalesTabState extends ConsumerState<MdSalesTab> {
  String _trend = 'Revenue';
  String _metric = 'Revenue';

  Widget _choices(
    List<String> options,
    String selected,
    ValueChanged<String> onSelected,
  ) => Wrap(
    spacing: 8,
    children: [
      for (final option in options)
        ChoiceChip(
          label: Text(context.t(option)),
          selected: selected == option,
          onSelected: (_) => onSelected(option),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => AsyncView<MdSales>(
    value: ref.watch(mdSalesProvider),
    onRetry: () => ref.invalidate(mdSalesProvider),
    data: (sales) => RefreshIndicator(
      onRefresh: () {
        ref.invalidate(mdTeamsProvider);
        return ref.refresh(mdSalesProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: _content(sales),
      ),
    ),
  );

  List<Widget> _content(MdSales sales) {
    final largest = sales.stages.fold(
      0,
      (max, s) => s.value > max ? s.value : max,
    );
    return [
      KpiGrid([
        Kpi(context.t('Total leads'), '${sales.total}'),
        Kpi(context.t('Active'), '${sales.active}'),
        Kpi(context.t('Converted'), '${sales.won}'),
        Kpi(context.t('Win rate'), '${sales.winRate}%'),
      ]),
      Panel(
        title: context.t('Sales trend'),
        children: [
          _choices(
            const ['Revenue', 'Count'],
            _trend,
            (value) => setState(() => _trend = value),
          ),
          const SizedBox(height: 12),
          TrendChart(
            labels: [for (final d in sales.trend) context.t(d.day)],
            series: [
              _trend == 'Revenue'
                  ? ChartSeries(
                      context.t('Revenue'),
                      [for (final d in sales.trend) d.revenue],
                      context.desk.accent,
                      money: true,
                    )
                  : ChartSeries(context.t('New Leads'), [
                      for (final d in sales.trend) d.count,
                    ], context.desk.success),
            ],
          ),
          const SizedBox(height: 8),
          Muted(sales.observation),
        ],
      ),
      Panel(
        title: context.t('Conversion funnel'),
        children: [
          ShareBars([
            for (final stage in sales.stages)
              (
                label: context.t(stage.name),
                value: '${stage.value}',
                share: largest > 0 ? stage.value / largest : 0,
              ),
          ]),
          for (final signal in sales.signals)
            InfoRow(
              context.t(signal.label),
              '${signal.value} · ${context.t(signal.metric)}',
            ),
        ],
      ),
      _contribution(sales),
      SectionTitle(context.t('Team performance')),
      for (final team in sales.teams)
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                team.team,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Muted(
                context.t('{leads} leads · {converted} converted', {
                  'leads': team.leads,
                  'converted': team.won,
                }),
              ),
              InfoRow(context.t('Win rate'), '${team.winRate}%'),
            ],
          ),
        ),
      SectionTitle(context.t('Insights')),
      for (final insight in sales.insights)
        AdminCard(
          onTap: () => DefaultTabController.of(context).animateTo(1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(insight.title), Muted(insight.evidence)],
          ),
        ),
    ];
  }

  /// Revenue comes from the teams report; the sales report has none per team.
  Widget _contribution(MdSales sales) {
    final chart = switch (_metric) {
      'Revenue' =>
        ref
            .watch(mdTeamsProvider)
            .when(
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => TextButton(
                onPressed: () => ref.invalidate(mdTeamsProvider),
                child: Text(
                  '${context.t(errorMessage(error))} ${context.t('Retry')}',
                ),
              ),
              data: (teams) => Column(
                children: [
                  ColumnsChart(
                    money: true,
                    labels: [for (final t in teams) t.name],
                    values: [for (final t in teams) t.revenue],
                  ),
                  for (final team in teams)
                    InfoRow(team.name, formatInr(team.revenue)),
                ],
              ),
            ),
      'Leads' => ColumnsChart(
        labels: [for (final t in sales.teams) t.team],
        values: [for (final t in sales.teams) t.leads],
      ),
      _ => ColumnsChart(
        labels: [for (final t in sales.teams) t.team],
        values: [for (final t in sales.teams) t.winRate],
      ),
    };
    return Panel(
      title: context.t('Team contribution'),
      children: [
        _choices(
          const ['Revenue', 'Leads', 'Conversion'],
          _metric,
          (value) => setState(() => _metric = value),
        ),
        const SizedBox(height: 12),
        chart,
      ],
    );
  }
}
