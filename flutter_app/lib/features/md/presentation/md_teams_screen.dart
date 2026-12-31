import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class MdTeamsScreen extends ConsumerWidget {
  const MdTeamsScreen({super.key});

  Future<void> _reload(WidgetRef ref) {
    ref.invalidate(mdSalesProvider);
    ref.invalidate(mdMonitoringProvider);
    return ref.refresh(mdTeamsProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Teams'))),
      body: AsyncView<List<MdTeam>>(
        value: ref.watch(mdTeamsProvider),
        onRetry: () => ref.invalidate(mdTeamsProvider),
        isEmpty: (teams) => teams.isEmpty,
        emptyTitle: 'No teams yet',
        emptyIcon: Icons.groups_outlined,
        data: (teams) => RefreshIndicator(
          onRefresh: () => _reload(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: _content(context, ref, teams),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    List<MdTeam> teams,
  ) {
    num sum(num Function(MdTeam) of) =>
        teams.fold<num>(0, (total, team) => total + of(team));
    final leads = sum((t) => t.leads);
    final converted = sum((t) => t.converted);
    final revenue = sum((t) => t.revenue);
    final monitoring = ref.watch(mdMonitoringProvider);
    final sales = ref.watch(mdSalesProvider);
    Widget failed(Object error, VoidCallback retry) => Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(context.t(errorMessage(error))),
        TextButton(onPressed: retry, child: Text(context.t('Retry'))),
      ],
    );

    return [
      Muted(
        context.t('{teams} teams · {members} members', {
          'teams': teams.length,
          'members': sum((t) => t.salesCount),
        }),
      ),
      SectionTitle(context.t('Company performance')),
      KpiGrid([
        Kpi(context.t('Total leads'), '$leads'),
        Kpi(context.t('Converted'), '$converted'),
        Kpi(
          context.t('Win rate'),
          '${leads > 0 ? (converted * 100 / leads).round() : 0}%',
        ),
        Kpi(context.t('Revenue'), formatInrCompact(revenue)),
        Kpi(context.t('Orders'), '${sum((t) => t.orders)}'),
      ]),
      monitoring.when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) =>
            failed(error, () => ref.invalidate(mdMonitoringProvider)),
        data: (data) => _alerts(context, data),
      ),
      sales.when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) =>
            failed(error, () => ref.invalidate(mdSalesProvider)),
        data: (data) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(context.t('Deals overview')),
            KpiGrid([
              Kpi(context.t('Total deals'), '${data.total}'),
              Kpi(context.t('Active'), '${data.active}'),
              Kpi(context.t('Won'), '${data.won}'),
              Kpi(context.t('Deal win rate'), '${data.winRate}%'),
            ]),
          ],
        ),
      ),
      if (teams.length > 1) ...[
        _byTeam(context, 'Leads by team', teams, (t) => t.leads, leads),
        _byTeam(
          context,
          'Revenue by team',
          teams,
          (t) => t.revenue,
          revenue,
          money: true,
        ),
      ],
      SectionTitle(context.t('Team details')),
      for (final team in teams) _team(context, team),
    ];
  }

  Widget _alerts(BuildContext context, MdMonitoring data) {
    final high = data.alerts.where((a) => a.severity == 'High').length;
    return Panel(
      title: context.t('Active alerts ({count})', {
        'count': data.alerts.length,
      }),
      link: context.t('Monitoring'),
      onLink: () => context.push('/performance?tab=monitoring'),
      children: [
        Muted(
          high > 0
              ? context.t('{count} high severity', {'count': high})
              : context.t('All clear'),
        ),
        for (final alert in data.alerts.take(10))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(alert.title), Muted(alert.message)],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(
                  label: alert.severity,
                  color: alert.severity == 'High'
                      ? context.desk.error
                      : context.desk.warning,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _byTeam(
    BuildContext context,
    String title,
    List<MdTeam> teams,
    num Function(MdTeam) of,
    num total, {
    bool money = false,
  }) {
    final sorted = [...teams]..sort((a, b) => of(b).compareTo(of(a)));
    return Panel(
      title: context.t(title),
      children: [
        ShareBars([
          for (final team in sorted)
            (
              label: team.name,
              value: money ? formatInr(of(team)) : '${of(team)}',
              share: total > 0 ? of(team) / total : 0,
            ),
        ]),
      ],
    );
  }

  Widget _team(BuildContext context, MdTeam team) => AdminCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(team.name, style: Theme.of(context).textTheme.titleMedium),
        Muted(context.t('Manager: {name}', {'name': context.t(team.manager)})),
        const SizedBox(height: 8),
        InfoRow(context.t('Sales members'), '${team.salesCount}'),
        InfoRow(context.t('Leads'), '${team.leads}'),
        InfoRow(context.t('Converted'), '${team.converted}'),
        InfoRow(context.t('Win rate'), '${team.conversionRate}%'),
        InfoRow(context.t('Paid revenue'), formatInr(team.revenue)),
        InfoRow(context.t('Orders'), '${team.orders}'),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(
            context.t('{count} members', {'count': team.members.length}),
          ),
          children: [
            for (final member in team.members)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.circle,
                  size: 10,
                  color: member.status == 'active'
                      ? context.desk.success
                      : context.desk.textMuted,
                ),
                title: Text(member.name),
                subtitle: Text(
                  '${context.t(roleLabel(member.role))} · ${member.email}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/employee-lookup/${member.id}'),
              ),
          ],
        ),
      ],
    ),
  );
}
