import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/charts.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

enum _View { daily, weekly, monthly }

/// The thirty daily figures summed by seven-day block or by calendar month.
List<({String date, num value})> _grouped(
  List<({String date, num value})> daily,
  _View view,
) {
  if (view == _View.daily) return daily;
  final groups = <String, num>{};
  for (final (i, day) in daily.indexed) {
    final key = view == _View.weekly
        ? daily[i - i % 7].date
        : day.date.split(' ').first;
    groups[key] = (groups[key] ?? 0) + day.value;
  }
  return [for (final e in groups.entries) (date: e.key, value: e.value)];
}

Color _severity(BuildContext context, String severity) => switch (severity) {
  'High' => context.desk.error,
  'Medium' => context.desk.warning,
  _ => context.desk.info,
};

class _DeltaPill extends StatelessWidget {
  const _DeltaPill(this.delta);

  final String delta;

  @override
  Widget build(BuildContext context) {
    final trimmed = delta.trim();
    final Color color;
    if (trimmed.startsWith('+') && trimmed != '+0%' && trimmed != '+0') {
      color = context.desk.success;
    } else if (trimmed.startsWith('-') && trimmed != '-0%' && trimmed != '-0') {
      color = context.desk.error;
    } else {
      color = context.desk.textMuted;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        trimmed,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class MdRevenueScreen extends ConsumerStatefulWidget {
  const MdRevenueScreen({super.key});

  @override
  ConsumerState<MdRevenueScreen> createState() => _MdRevenueScreenState();
}

class _MdRevenueScreenState extends ConsumerState<MdRevenueScreen> {
  _View _view = _View.daily;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Revenue')),
        actions: [
          IconButton(
            tooltip: context.t('Invoices'),
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.push('/md-invoices'),
          ),
        ],
      ),
      body: AsyncView<MdRevenue>(
        value: ref.watch(mdRevenueProvider),
        onRetry: () => ref.invalidate(mdRevenueProvider),
        data: (revenue) => RefreshIndicator(
          onRefresh: () => ref.refresh(mdRevenueProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: _content(context, revenue),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, MdRevenue revenue) {
    final points = _grouped(revenue.daily, _view);
    final top = revenue.breakdown.take(5).toList();
    final others = revenue.breakdown
        .skip(5)
        .fold<num>(0, (sum, b) => sum + b.value);
    final parts = [
      for (final b in top) (name: context.t(b.name), value: b.value),
      if (others > 0) (name: context.t('Others'), value: others),
    ];
    final highest = parts.fold<num>(
      0,
      (max, p) => p.value > max ? p.value : max,
    );
    return [
      KpiGrid([
        for (final kpi in revenue.kpis)
          Kpi(
            context.t(kpi.label),
            rupeeText(kpi.value),
            change: kpi.change,
            trend: kpi.trend,
          ),
      ]),
      Panel(
        title: context.t('Revenue trend'),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (view, label) in const [
                (_View.daily, 'Daily'),
                (_View.weekly, 'Weekly'),
                (_View.monthly, 'Monthly'),
              ])
                ChoiceChip(
                  label: Text(context.t(label)),
                  selected: _view == view,
                  onSelected: (_) => setState(() => _view = view),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TrendChart(
            height: 220,
            labels: [for (final p in points) p.date],
            series: [
              ChartSeries(
                context.t('Revenue'),
                [for (final p in points) p.value],
                context.desk.accent,
                money: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Muted(revenue.insight),
        ],
      ),
      SectionTitle(context.t('Weekly summary')),
      for (final week in revenue.weeks)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  week.period,
                  style: TextStyle(color: context.desk.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                rupeeText(week.revenue),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              _DeltaPill(week.delta),
            ],
          ),
        ),
      Panel(
        title: context.t('Revenue by week'),
        children: [
          ShareBars([
            for (final part in parts)
              (
                label: part.name,
                value: formatInr(part.value),
                share: highest > 0 ? part.value / highest : 0,
              ),
          ]),
        ],
      ),
      Panel(
        title: context.t('Overdue invoices'),
        link: context.t('Sales'),
        onLink: () => context.push('/performance'),
        children: [
          if (revenue.risks.isEmpty) Muted(context.t('No invoice is overdue.')),
          for (final risk in revenue.risks.take(5))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.circle,
                size: 12,
                color: _severity(context, risk.severity),
              ),
              title: Text(risk.signal),
              subtitle: Text(
                '${rupeeText(risk.metric)} · ${risk.delta} · '
                '${context.t('Due {date}', {'date': risk.detected})}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showRisk(context, risk),
            ),
        ],
      ),
      for (final insight in revenue.aiInsights.take(1))
        Panel(
          title: context.t(insight.title),
          link: context.t('Scan Operations'),
          onLink: () => context.push('/performance'),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusBadge(
                label: insight.tag,
                color: insight.tag == 'Healthy'
                    ? context.desk.success
                    : context.desk.warning,
              ),
            ),
            for (final line in insight.evidence) Muted(line),
          ],
        ),
    ];
  }

  void _showRisk(
    BuildContext context,
    ({
      String signal,
      String severity,
      String metric,
      String delta,
      String detected,
    })
    risk,
  ) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              sheet.t('Signal Analysis'),
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusBadge(
                label: risk.severity,
                color: _severity(sheet, risk.severity),
              ),
            ),
            const SizedBox(height: 8),
            Text(risk.signal),
            const SizedBox(height: 8),
            InfoRow(sheet.t('Amount'), rupeeText(risk.metric)),
            InfoRow(sheet.t('Days overdue'), risk.delta),
            InfoRow(sheet.t('Due date'), risk.detected),
          ],
        ),
      ),
    );
  }
}
