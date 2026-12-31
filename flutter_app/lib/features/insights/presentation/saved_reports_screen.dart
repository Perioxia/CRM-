import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/data/repositories/insights_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/csv_share.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/report_dashboard.dart';
import 'package:perioxia_crm/features/insights/presentation/report_result_view.dart';
import 'package:perioxia_crm/features/insights/presentation/report_schedule_panel.dart';
import 'package:perioxia_crm/features/insights/providers/insights_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const _groupBy = {
  ReportType.leadsInvoices: [
    ('date', 'Date'),
    ('source', 'Source'),
    ('service_type', 'Product'),
  ],
  ReportType.dealsPipeline: [('stage', 'Stage'), ('owner', 'Owner')],
  ReportType.gstInvoices: [('date', 'Date'), ('status', 'Status')],
};

/// The web's `/reports`: named filter sets to run, export, pin and schedule.
class SavedReportsScreen extends ConsumerStatefulWidget {
  const SavedReportsScreen({super.key});

  @override
  ConsumerState<SavedReportsScreen> createState() => _SavedReportsScreenState();
}

class _SavedReportsScreenState extends ConsumerState<SavedReportsScreen> {
  final _name = TextEditingController();
  ReportType _type = ReportType.leadsInvoices;
  ReportFilters _filters = ReportFilters.empty(ReportType.leadsInvoices);
  SavedReport? _selected;

  /// The report whose result is shown.
  SavedReport? _ran;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _reload() {
    ref.invalidate(reportDashboardProvider);
    ref.invalidate(reportScheduleProvider);
    ref.invalidate(reportRunProvider);
    return ref.refresh(savedReportsProvider.future);
  }

  void _select(SavedReport report) => setState(() {
    _selected = report;
    _type = report.type;
    _filters = report.filters;
    _ran = null;
  });

  void _run(bool canEdit) {
    final report = _selected;
    if (report == null) {
      showNote(
        context,
        context.t(
          canEdit
              ? 'Save the report, then run it.'
              : 'Select a saved report to run.',
        ),
      );
      return;
    }
    ref.invalidate(reportRunProvider((id: report.id, type: report.type)));
    setState(() => _ran = report);
  }

  Future<void> _save(WriteRunner run) async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showNote(context, context.t('Name this report'));
      return;
    }
    final repository = ref.read(insightsRepositoryProvider);
    final type = _type;
    final filters = _filters;
    int? id;
    await run(
      () async => id = await repository.saveReport(
        name: name,
        type: type,
        filters: filters,
      ),
      success: 'Report saved',
      onSuccess: () {
        _name.clear();
        setState(
          () => _selected = SavedReport(
            id: id!,
            name: name,
            type: type,
            filters: filters,
          ),
        );
        ref.invalidate(savedReportsProvider);
      },
    );
  }

  Future<void> _delete(SavedReport report, WriteRunner run) async {
    final yes = await confirmAction(
      context,
      title: context.t('Delete report?'),
      message: context.t(
        'Delete {name}? Its dashboard widgets are removed too.',
        {'name': report.name},
      ),
      confirm: context.t('Delete'),
      destructive: true,
    );
    if (!yes || !mounted) return;
    await run(
      () => ref.read(insightsRepositoryProvider).deleteReport(report.id),
      success: 'Report deleted',
      onSuccess: () {
        setState(() {
          if (_selected?.id == report.id) _selected = null;
          if (_ran?.id == report.id) _ran = null;
        });
        ref.invalidate(savedReportsProvider);
        ref.invalidate(reportDashboardProvider);
        ref.invalidate(reportScheduleProvider);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = appRoleOf(ref.watch(authProvider).user);
    final canEdit = role == AppRole.admin || role == AppRole.md;
    final ran = _ran;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Saved reports'))),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Muted(
              context.t(
                'Name a filter set, re-run it, export CSV, pin it on the dashboard',
              ),
            ),
            _form(canEdit),
            _library(canEdit),
            if (ran != null)
              Panel(
                title: context.t('Result: {name}', {'name': ran.name}),
                children: [
                  ReportResultView(
                    key: ValueKey(ran.id),
                    report: (id: ran.id, type: ran.type),
                  ),
                ],
              ),
            ReportDashboardPanel(selected: _selected, canEdit: canEdit),
            if (canEdit) const ReportSchedulePanel(),
          ],
        ),
      ),
    );
  }

  Widget _form(bool canEdit) {
    const gap = SizedBox(height: 8);
    return Panel(
      title: context.t('Filters'),
      children: [
        FilterSelect<ReportType>(
          label: context.t('Report type'),
          value: _type,
          options: [for (final t in ReportType.values) (t, context.t(t.label))],
          onChanged: (type) => setState(() {
            _type = type!;
            _filters = ReportFilters.empty(type);
            _ran = null;
          }),
        ),
        gap,
        DateField(
          label: context.t('Start date'),
          value: _filters.startDate,
          onChanged: (value) => setState(
            () => _filters = _filters.copyWith(startDate: () => value),
          ),
        ),
        gap,
        DateField(
          label: context.t('End date'),
          value: _filters.endDate,
          onChanged: (value) => setState(
            () => _filters = _filters.copyWith(endDate: () => value),
          ),
        ),
        gap,
        FilterSelect<String>(
          label: context.t('Group by'),
          value: _filters.groupBy,
          options: [
            for (final (value, label) in _groupBy[_type]!)
              (value, context.t(label)),
          ],
          onChanged: (value) =>
              setState(() => _filters = _filters.copyWith(groupBy: value)),
        ),
        if (_type == ReportType.leadsInvoices) ...[
          gap,
          FilterSelect<String>(
            label: context.t('Source'),
            value: _filters.source,
            all: context.t('All sources'),
            options: [for (final s in reportSources) (s, context.t(s))],
            onChanged: (value) => setState(
              () => _filters = _filters.copyWith(source: () => value),
            ),
          ),
          gap,
          FilterSelect<String>(
            label: context.t('Product'),
            value: _filters.product,
            all: context.t('All products'),
            options: [for (final p in reportProducts) (p, context.t(p))],
            onChanged: (value) => setState(
              () => _filters = _filters.copyWith(product: () => value),
            ),
          ),
        ],
        if (_type == ReportType.gstInvoices) ...[
          gap,
          FilterSelect<String>(
            label: context.t('Status'),
            value: _filters.status,
            all: context.t('All statuses'),
            options: [for (final s in reportStatuses) (s, context.t(s))],
            onChanged: (value) => setState(
              () => _filters = _filters.copyWith(status: () => value),
            ),
          ),
        ],
        gap,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton(
              onPressed: () => _run(canEdit),
              child: Text(context.t('Run selected')),
            ),
            WriteBuilder(
              builder: (context, run) => OutlinedButton.icon(
                onPressed: run == null || _selected == null
                    ? null
                    : () {
                        final origin = shareOrigin(context);
                        final share = ref.read(csvSharerProvider);
                        final repository = ref.read(insightsRepositoryProvider);
                        final id = _selected!.id;
                        run(
                          () async =>
                              share(await repository.reportCsv(id), origin),
                        );
                      },
                icon: const Icon(Icons.download_outlined),
                label: Text(context.t('Download CSV')),
              ),
            ),
          ],
        ),
        if (canEdit) ...[
          gap,
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: context.t('Name this report'),
            ),
          ),
          gap,
          WriteBuilder(
            builder: (context, run) => FilledButton.tonal(
              onPressed: run == null ? null : () => _save(run),
              child: Text(context.t('Save')),
            ),
          ),
        ],
      ],
    );
  }

  Widget _library(bool canEdit) => Panel(
    title: context.t('Library'),
    children: ref
        .watch(savedReportsProvider)
        .when(
          loading: () => const [LinearProgressIndicator()],
          error: (error, _) => [
            Text(context.t(errorMessage(error))),
            TextButton(
              onPressed: () => ref.invalidate(savedReportsProvider),
              child: Text(context.t('Retry')),
            ),
          ],
          data: (reports) => [
            if (reports.isEmpty) Muted(context.t('No saved reports yet.')),
            for (final report in reports)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                selected: _selected?.id == report.id,
                selectedTileColor: context.desk.accentSubtle,
                title: Text(report.name),
                subtitle: Text(context.t(report.type.label)),
                onTap: () => _select(report),
                trailing: canEdit
                    ? WriteBuilder(
                        builder: (context, run) => IconButton(
                          tooltip: context.t('Delete {name}', {
                            'name': report.name,
                          }),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: run == null
                              ? null
                              : () => _delete(report, run),
                        ),
                      )
                    : null,
              ),
          ],
        ),
  );
}
