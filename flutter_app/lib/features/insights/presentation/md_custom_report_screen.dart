import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/data/repositories/insights_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/charts.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/insights/providers/insights_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// The web's `/md/reports`: company revenue and pipeline under filters.
class MdCustomReportScreen extends ConsumerStatefulWidget {
  const MdCustomReportScreen({super.key});

  @override
  ConsumerState<MdCustomReportScreen> createState() =>
      _MdCustomReportScreenState();
}

class _MdCustomReportScreenState extends ConsumerState<MdCustomReportScreen> {
  final _name = TextEditingController();
  String? _start;
  String? _end;
  String? _source;
  String? _product;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  ({String? start, String? end, String? source, String? product})
  get _filters =>
      (start: _start, end: _end, source: _source, product: _product);

  Future<void> _save(WriteRunner run) async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final repository = ref.read(insightsRepositoryProvider);
    await run(
      () => repository.saveReport(
        name: name,
        type: ReportType.leadsInvoices,
        filters: ReportFilters(
          startDate: _start,
          endDate: _end,
          source: _source,
          product: _product,
          groupBy: 'source',
        ),
      ),
      success: 'Saved. Open Saved reports to re-run or pin it.',
      onSuccess: _name.clear,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = customReportProvider(_filters);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Company report'))),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            ..._form(),
            ...ref
                .watch(provider)
                .when(
                  loading: () => const [LinearProgressIndicator()],
                  error: (error, _) => [
                    Text(
                      context.t(errorMessage(error)),
                      style: TextStyle(color: context.desk.error),
                    ),
                    TextButton(
                      onPressed: () => ref.invalidate(provider),
                      child: Text(context.t('Retry')),
                    ),
                  ],
                  data: _results,
                ),
          ],
        ),
      ),
    );
  }

  List<Widget> _form() => [
    DateField(
      label: context.t('Start date'),
      value: _start,
      onChanged: (value) => setState(() => _start = value),
    ),
    const SizedBox(height: 8),
    DateField(
      label: context.t('End date'),
      value: _end,
      onChanged: (value) => setState(() => _end = value),
    ),
    const SizedBox(height: 8),
    FilterSelect<String>(
      label: context.t('Lead source'),
      value: _source,
      all: context.t('All sources'),
      options: [for (final s in reportSources) (s, context.t(s))],
      onChanged: (value) => setState(() => _source = value),
    ),
    const SizedBox(height: 8),
    FilterSelect<String>(
      label: context.t('Product line'),
      value: _product,
      all: context.t('All products'),
      options: [for (final p in reportProducts) (p, context.t(p))],
      onChanged: (value) => setState(() => _product = value),
    ),
    const SizedBox(height: 8),
    TextField(
      controller: _name,
      decoration: InputDecoration(labelText: context.t('Name this report')),
    ),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        WriteBuilder(
          builder: (context, run) => FilledButton(
            onPressed: run == null ? null : () => _save(run),
            child: Text(context.t('Save report')),
          ),
        ),
        OutlinedButton(
          onPressed: () =>
              setState(() => _start = _end = _source = _product = null),
          child: Text(context.t('Clear filters')),
        ),
        TextButton(
          onPressed: () => context.push('/saved-reports'),
          child: Text(context.t('Saved reports')),
        ),
      ],
    ),
    const SizedBox(height: 8),
  ];

  List<Widget> _results(LeadReport report) {
    final byRevenue = [...report.chart]
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    final byLeads = [...report.chart]
      ..sort((a, b) => b.leads.compareTo(a.leads));
    final highest = byRevenue.isEmpty ? 0 : byRevenue.first.revenue;
    return [
      SectionTitle(context.t('Key metrics')),
      KpiGrid([
        Kpi(
          context.t('Total revenue'),
          formatInr(report.revenue),
          sub: context.t('Across {count} invoices', {'count': report.invoices}),
        ),
        Kpi(
          context.t('Total leads'),
          '${report.leads}',
          sub: context.t('Pipeline opportunities'),
        ),
        Kpi(
          context.t('Converted'),
          '${report.converted}',
          sub: context.t('{percent}% win rate', {'percent': report.winRate}),
        ),
        Kpi(
          context.t('Active filter'),
          '${report.rows.length}',
          sub:
              '${context.t(_source ?? 'All sources')} · '
              '${context.t(_product ?? 'All products')}',
        ),
      ]),
      if (report.chart.isNotEmpty) ...[
        Panel(
          title: context.t('Revenue by segment'),
          children: [
            ShareBars([
              for (final c in byRevenue)
                (
                  label: c.name,
                  value: formatInr(c.revenue),
                  share: highest > 0 ? c.revenue / highest : 0,
                ),
            ]),
          ],
        ),
        Panel(
          title: context.t('Leads by segment'),
          children: [
            ShareBars(color: context.desk.success, [
              for (final c in byLeads)
                (
                  label: c.name,
                  value: '${c.leads}',
                  share: report.leads > 0 ? c.leads / report.leads : 0,
                ),
            ]),
          ],
        ),
      ],
      SectionTitle(context.t('Transactions (top 50)')),
      if (report.rows.isEmpty)
        Muted(context.t('No transactions match the current filters.')),
      for (final row in report.rows)
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                row.client,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Muted('${row.id} · ${formatDate(row.date)}'),
              Muted('${row.source} · ${row.product}'),
              InfoRow(context.t(row.status), formatInr(row.amount)),
            ],
          ),
        ),
    ];
  }
}
