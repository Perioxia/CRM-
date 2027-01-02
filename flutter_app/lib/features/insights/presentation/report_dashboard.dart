import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/data/repositories/insights_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/report_result_view.dart';
import 'package:perioxia_crm/features/insights/providers/insights_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

const _visualizations = [
  ('kpi', 'KPI'),
  ('chart', 'Chart'),
  ('table', 'Table'),
];

String _vizLabel(String value) => switch (value.toLowerCase()) {
  'kpi' => 'KPI',
  'chart' => 'Chart',
  'table' => 'Table',
  _ => value,
};

Color _vizColor(BuildContext context, String value) =>
    switch (value.toLowerCase()) {
      'kpi' => context.desk.accent,
      'chart' => context.desk.info,
      _ => context.desk.textSecondary,
    };

/// The company's pinned reports.
class ReportDashboardPanel extends ConsumerStatefulWidget {
  const ReportDashboardPanel({
    super.key,
    required this.selected,
    required this.canEdit,
  });

  /// The report "Pin selected" would pin.
  final SavedReport? selected;
  final bool canEdit;

  @override
  ConsumerState<ReportDashboardPanel> createState() =>
      _ReportDashboardPanelState();
}

class _ReportDashboardPanelState extends ConsumerState<ReportDashboardPanel> {
  String _visualization = 'kpi';

  void _reload() => ref.invalidate(reportDashboardProvider);

  /// Positions can tie or have gaps, so the new order is written out in full.
  Future<void> _move(
    List<DashboardWidgetRow> widgets,
    int index,
    int delta,
    WriteRunner run,
  ) async {
    final order = [...widgets];
    order.insert(index + delta, order.removeAt(index));
    final repository = ref.read(insightsRepositoryProvider);
    await run(() async {
      try {
        for (final (position, widget) in order.indexed) {
          if (widget.position != position) {
            await repository.moveWidget(widget.id, position);
          }
        }
      } finally {
        if (mounted) _reload();
      }
    });
  }

  Future<void> _remove(DashboardWidgetRow row, WriteRunner run) async {
    final yes = await confirmAction(
      context,
      title: context.t('Remove widget?'),
      message: context.t('Remove {name} from the company dashboard?', {
        'name': row.title ?? row.reportName,
      }),
      confirm: context.t('Remove'),
      destructive: true,
    );
    if (!yes || !mounted) return;
    await run(
      () => ref.read(insightsRepositoryProvider).removeWidget(row.id),
      onSuccess: _reload,
    );
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(reportDashboardProvider)
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => Column(
          children: [
            Text(context.t(errorMessage(error))),
            TextButton(onPressed: _reload, child: Text(context.t('Retry'))),
          ],
        ),
        data: (dashboard) => Panel(
          title: context.t(dashboard.name),
          children: [
            if (widget.canEdit) ..._pin(),
            if (dashboard.widgets.isEmpty)
              Muted(context.t('No widgets yet. Save a report and pin it.')),
            for (final (index, row) in dashboard.widgets.indexed)
              _card(dashboard.widgets, index, row),
          ],
        ),
      );

  List<Widget> _pin() => [
    FilterSelect<String>(
      label: context.t('Visualization'),
      value: _visualization,
      options: [
        for (final (value, label) in _visualizations) (value, context.t(label)),
      ],
      onChanged: (value) => setState(() => _visualization = value!),
    ),
    const SizedBox(height: 8),
    WriteBuilder(
      builder: (context, run) => OutlinedButton.icon(
        onPressed: run == null || widget.selected == null
            ? null
            : () => run(
                () => ref
                    .read(insightsRepositoryProvider)
                    .pinWidget(widget.selected!.id, _visualization),
                success: 'Pinned to the dashboard',
                onSuccess: _reload,
              ),
        icon: const Icon(Icons.push_pin_outlined),
        label: Text(context.t('Pin selected')),
      ),
    ),
    const SizedBox(height: 8),
  ];

  Widget _card(
    List<DashboardWidgetRow> all,
    int index,
    DashboardWidgetRow row,
  ) => AdminCard(
    key: ValueKey(row.id),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              row.title ?? row.reportName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            StatusBadge(
              label: _vizLabel(row.visualization),
              color: _vizColor(context, row.visualization),
            ),
          ],
        ),
        if (widget.canEdit)
          WriteBuilder(
            builder: (context, run) => Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: context.t('Move up'),
                  icon: const Icon(Icons.arrow_upward),
                  onPressed: run == null || index == 0
                      ? null
                      : () => _move(all, index, -1, run),
                ),
                IconButton(
                  tooltip: context.t('Move down'),
                  icon: const Icon(Icons.arrow_downward),
                  onPressed: run == null || index == all.length - 1
                      ? null
                      : () => _move(all, index, 1, run),
                ),
                IconButton(
                  tooltip: context.t('Remove widget'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: run == null ? null : () => _remove(row, run),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        ReportResultView(
          report: (id: row.reportId, type: row.type),
          only: row.visualization,
        ),
      ],
    ),
  );
}
