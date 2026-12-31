import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/data/repositories/insights_repository.dart';
import 'package:perioxia_crm/data/repositories/md_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/csv_share.dart';
import 'package:perioxia_crm/features/insights/presentation/charts.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/insights/providers/insights_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

class MdClientsListScreen extends ConsumerStatefulWidget {
  const MdClientsListScreen({super.key});

  @override
  ConsumerState<MdClientsListScreen> createState() =>
      _MdClientsListScreenState();
}

class _MdClientsListScreenState extends ConsumerState<MdClientsListScreen> {
  String _search = '';
  late final _clients = PagedListController<MdClient>(
    (skip, limit) => ref
        .read(mdRepositoryProvider)
        .clients(skip: skip, limit: limit, search: _search),
  );

  @override
  void dispose() {
    _clients.dispose();
    super.dispose();
  }

  Future<void> _open(int id) async {
    await context.push('/clients/$id');
    if (mounted) await _clients.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.t('Company Clients')),
          actions: [_exportButton()],
          bottom: TabBar(
            tabs: [
              Tab(text: context.t('Clients')),
              Tab(text: context.t('Portfolio')),
            ],
          ),
        ),
        body: TabBarView(children: [_roster(), const _Portfolio()]),
      ),
    );
  }

  Widget _exportButton() => WriteBuilder(
    builder: (context, run) => IconButton(
      tooltip: context.t('Export CSV'),
      icon: const Icon(Icons.download_outlined),
      onPressed: run == null
          ? null
          : () {
              final origin = shareOrigin(context);
              final share = ref.read(csvSharerProvider);
              run(
                () async => share(
                  await ref.read(insightsRepositoryProvider).clientsCsv(),
                  origin,
                ),
              );
            },
    ),
  );

  Widget _roster() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SearchField(
            hint: 'Search clients',
            onChanged: (value) {
              _search = value;
              _clients.reload();
            },
          ),
        ),
        ListenableBuilder(
          listenable: _clients,
          builder: (context, _) => _clients.total == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Muted(
                    context.t('Total: {count}', {'count': _clients.total}),
                  ),
                ),
        ),
        Expanded(
          child: PagedListView<MdClient>(
            controller: _clients,
            emptyTitle: 'No clients found',
            emptyIcon: Icons.business_outlined,
            itemBuilder: (context, client) => AdminCard(
              onTap: () => _open(client.id),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: context.desk.accentSubtle,
                    foregroundColor: context.desk.accent,
                    child: Text(initialOf(client.name)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          client.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (client.company?.isNotEmpty ?? false)
                          Muted(client.company!),
                        if (client.owner != null) Muted(client.owner!),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Portfolio extends ConsumerWidget {
  const _Portfolio();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      AsyncView<MdClientSummary>(
        value: ref.watch(mdClientSummaryProvider),
        onRetry: () => ref.invalidate(mdClientSummaryProvider),
        data: (summary) => RefreshIndicator(
          onRefresh: () => ref.refresh(mdClientSummaryProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              KpiGrid([
                Kpi(context.t('Total clients'), '${summary.total}'),
                Kpi(
                  context.t('Active Retention'),
                  '${summary.retention.toStringAsFixed(1)}%',
                  color: context.desk.success,
                ),
                Kpi(context.t('Active'), '${summary.active}'),
              ]),
              Panel(
                title: context.t('Growth'),
                children: [
                  TrendChart(
                    area: true,
                    labels: [
                      for (final g in summary.growth) context.t(g.month),
                    ],
                    series: [
                      ChartSeries(context.t('Clients'), [
                        for (final g in summary.growth) g.clients,
                      ], context.desk.accent),
                    ],
                  ),
                ],
              ),
              Panel(
                title: context.t('Client health'),
                children: [
                  DonutChart([
                    for (final health in summary.health)
                      (
                        label: context.t(health.name),
                        value: health.count,
                        color: switch (health.name) {
                          'Healthy' => context.desk.success,
                          'At Risk' => context.desk.warning,
                          _ => context.desk.error,
                        },
                      ),
                  ]),
                ],
              ),
            ],
          ),
        ),
      );
}
