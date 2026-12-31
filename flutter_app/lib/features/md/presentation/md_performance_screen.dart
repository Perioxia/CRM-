import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class MdPerformanceScreen extends ConsumerWidget {
  const MdPerformanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.t('Performance')),
          bottom: TabBar(
            tabs: [
              Tab(text: context.t('Sales')),
              Tab(text: context.t('Monitoring')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            AsyncView<MdSales>(
              value: ref.watch(mdSalesProvider),
              onRetry: () => ref.invalidate(mdSalesProvider),
              data: (sales) => RefreshIndicator(
                onRefresh: () => ref.refresh(mdSalesProvider.future),
                child: _sales(context, sales),
              ),
            ),
            AsyncView<MdMonitoring>(
              value: ref.watch(mdMonitoringProvider),
              onRetry: () => ref.invalidate(mdMonitoringProvider),
              data: (monitoring) => RefreshIndicator(
                onRefresh: () => ref.refresh(mdMonitoringProvider.future),
                child: _monitoring(context, monitoring),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sales(BuildContext context, MdSales sales) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      StatGrid([
        (context.t('Total leads'), '${sales.total}'),
        (context.t('Active'), '${sales.active}'),
        (context.t('Converted'), '${sales.won}'),
        (context.t('Win rate'), '${sales.winRate}%'),
      ]),
      const SizedBox(height: 12),
      Muted(sales.observation),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(insight.title), Muted(insight.evidence)],
          ),
        ),
    ],
  );

  Widget _monitoring(BuildContext context, MdMonitoring monitoring) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      if (monitoring.alerts.isEmpty) Muted(context.t('No alerts.')),
      for (final alert in monitoring.alerts)
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(Icons.warning_amber_outlined, color: context.desk.error),
                  Text(
                    alert.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  StatusBadge(label: alert.severity),
                ],
              ),
              Muted(alert.message),
            ],
          ),
        ),
      SectionTitle(context.t('Team status')),
      for (final team in monitoring.teams)
        InfoRow(team.team, context.t('{count} leads', {'count': team.leads})),
      SectionTitle(context.t('Insights')),
      for (final note in monitoring.notes)
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(note.title), Muted(note.evidence)],
          ),
        ),
    ],
  );
}
