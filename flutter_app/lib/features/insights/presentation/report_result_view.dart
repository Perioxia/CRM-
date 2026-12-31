import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/charts.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/insights/providers/insights_providers.dart';

/// Rows shown before the rest are asked for.
const _preview = 10;

/// A report run. [only] picks `kpi`, `chart` or `table`, as a widget does.
class ReportResultView extends ConsumerStatefulWidget {
  const ReportResultView({super.key, required this.report, this.only});

  final ({int id, ReportType type}) report;
  final String? only;

  @override
  ConsumerState<ReportResultView> createState() => _ReportResultViewState();
}

class _ReportResultViewState extends ConsumerState<ReportResultView> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final provider = reportRunProvider(widget.report);
    return ref
        .watch(provider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => Column(
            children: [
              Text(context.t(errorMessage(error))),
              TextButton(
                onPressed: () => ref.invalidate(provider),
                child: Text(context.t('Retry')),
              ),
            ],
          ),
          data: (result) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.only == null || widget.only == 'kpi')
                KpiGrid([
                  for (final f in result.figures)
                    Kpi(context.t(f.label), f.value),
                ]),
              if (widget.only == null || widget.only == 'chart') ...[
                const SizedBox(height: 12),
                _chart(result),
              ],
              if (widget.only == null || widget.only == 'table')
                ..._table(result),
            ],
          ),
        );
  }

  Widget _chart(ReportResult result) {
    if (result.bars.isEmpty) {
      return Muted(context.t('No breakdown for this filter.'));
    }
    final highest = result.bars.fold(1, (m, b) => b.count > m ? b.count : m);
    return ShareBars([
      for (final bar in result.bars)
        (label: bar.name, value: '${bar.count}', share: bar.count / highest),
    ]);
  }

  List<Widget> _table(ReportResult result) => [
    const SizedBox(height: 8),
    if (result.rows.isEmpty) Muted(context.t('No rows in this range.')),
    for (final row in _all ? result.rows : result.rows.take(_preview))
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Text(row.title), Muted(row.detail)],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatInr(row.amount),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    if (!_all && result.rows.length > _preview)
      TextButton(
        onPressed: () => setState(() => _all = true),
        child: Text(
          context.t('Show all {count} rows', {'count': result.rows.length}),
        ),
      ),
  ];
}
