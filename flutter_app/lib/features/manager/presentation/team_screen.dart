import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_manager.dart';
import 'package:perioxia_crm/data/models/team.dart';
import 'package:perioxia_crm/data/repositories/manager_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/manager/providers/manager_dashboard_provider.dart';
import 'package:perioxia_crm/features/team/team_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class TeamScreen extends ConsumerWidget {
  const TeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref
        .watch(myTeamsProvider)
        .whenOrNull(data: (mine) => mine.activeTeam);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.t('Team')),
          bottom: TabBar(
            tabs: [
              Tab(text: context.t('Overview')),
              Tab(text: context.t('Roster')),
            ],
          ),
        ),
        body: AsyncView<TeamOverview>(
          value: ref.watch(managerTeamOverviewProvider),
          onRetry: () => ref.invalidate(managerTeamOverviewProvider),
          data: (overview) => TabBarView(
            children: [
              _tab(ref, _overview(context, overview)),
              _tab(ref, _roster(context, overview, team)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(WidgetRef ref, List<Widget> children) => RefreshIndicator(
    onRefresh: () => ref.refresh(managerTeamOverviewProvider.future),
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: children,
    ),
  );

  List<Widget> _overview(BuildContext context, TeamOverview overview) {
    final members = overview.members;
    if (members.isEmpty) {
      return [Muted(context.t('No sales executives in this team'))];
    }
    final pending = members.fold(0, (sum, m) => sum + (m.pendingTasks ?? 0));
    final overdue = members.fold(0, (sum, m) => sum + (m.overdueTasks ?? 0));
    final active = [
      for (final m in members)
        if (m.presence != null && m.presence != 'offline') m,
    ];
    final behind = [
      for (final m in members)
        if ((m.overdueTasks ?? 0) > 0) m,
    ];
    return [
      KpiGrid([
        Kpi(context.t('Members'), '${overview.total}'),
        Kpi(context.t('Online'), '${overview.online}'),
        Kpi(context.t('Offline'), '${overview.offline}'),
        Kpi(context.t('Active tasks'), '$pending'),
        Kpi(
          context.t('Risk alerts'),
          '${members.where((m) => (m.overdueTasks ?? 0) > 3).length}',
        ),
      ]),
      Panel(
        title: context.t('Task Execution'),
        children: [
          InfoRow(context.t('In Progress'), '$pending'),
          InfoRow(context.t('Overdue'), '$overdue'),
        ],
      ),
      Panel(
        title: context.t('Live Status'),
        children: [
          if (active.isEmpty) Muted(context.t('Nobody is active right now.')),
          for (final member in active)
            InfoRow(member.name, context.t(statusLabel(member.presence!))),
        ],
      ),
      Panel(
        title: context.t('Operational Support Needed'),
        children: [
          if (behind.isEmpty) Muted(context.t('No overdue team tasks.')),
          for (final member in behind)
            InfoRow(
              member.name,
              context.t('{count} overdue', {'count': member.overdueTasks}),
            ),
        ],
      ),
    ];
  }

  List<Widget> _roster(
    BuildContext context,
    TeamOverview overview,
    Team? team,
  ) {
    final members = overview.members;
    if (members.isEmpty) {
      return [Muted(context.t('No sales executives in this team'))];
    }
    final top = members.reduce((a, b) => a.orderCount > b.orderCount ? a : b);
    return [
      KpiGrid([
        Kpi(context.t('Active Agents'), '${members.length}'),
        Kpi(context.t('Top performer'), top.name),
        Kpi(
          context.t('Total Pipeline'),
          context.t('{count} leads', {
            'count': members.fold<int>(0, (sum, m) => sum + m.leadCount),
          }),
        ),
      ]),
      const SizedBox(height: 12),
      for (final member in members)
        _MemberCard(key: ValueKey(member.id), member: member, team: team),
    ];
  }
}

class _MemberCard extends ConsumerWidget {
  const _MemberCard({super.key, required this.member, required this.team});

  final TeamMember member;

  /// The active team, once known; removing needs it.
  final Team? team;

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    Team from,
  ) async {
    final ok = await confirmAction(
      context,
      title: context.t('Remove from team?'),
      message: context.t('Remove {name} from {team}?', {
        'name': member.name,
        'team': from.name,
      }),
      confirm: context.t('Remove'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await run(
      () => ref
          .read(managerRepositoryProvider)
          .removeTeamMember(from.id, member.id),
      success: 'Removed from team',
      onSuccess: () => ref.invalidate(managerTeamOverviewProvider),
    );
  }

  Future<void> _transfer(BuildContext context) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TransferSheet(member: member, fromTeamId: team?.id),
    );
    if (sent == true && context.mounted) {
      showNote(context, context.t('Transfer request sent to your admin'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presence = member.presence;
    return AdminCard(
      onTap: () => context.push('/team/${member.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                member.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (presence != null)
                StatusBadge(
                  label: statusLabel(presence),
                  color: switch (presence) {
                    'online' => context.desk.success,
                    'away' => context.desk.warning,
                    _ => context.desk.textMuted,
                  },
                ),
            ],
          ),
          Muted(member.email),
          Muted(
            context.t('Leads: {leads} · Orders: {orders}', {
              'leads': member.leadCount,
              'orders': member.orderCount,
            }),
          ),
          if (member.pendingTasks != null)
            Muted(
              context.t('Tasks pending: {pending} · overdue: {overdue}', {
                'pending': member.pendingTasks,
                'overdue': member.overdueTasks,
              }),
            ),
          Muted(
            context.t('Last active: {time}', {
              'time': member.lastActive == null
                  ? context.t('Never')
                  : formatDateTime(member.lastActive),
            }),
          ),
          WriteBuilder(
            builder: (context, run) => Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () => _transfer(context),
                  icon: const Icon(Icons.swap_horiz, size: 18),
                  label: Text(context.t('Transfer')),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: context.desk.error,
                  ),
                  onPressed: run == null || team == null
                      ? null
                      : () => _remove(context, ref, run, team!),
                  icon: const Icon(Icons.person_remove_outlined, size: 18),
                  label: Text(context.t('Remove')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferSheet extends ConsumerStatefulWidget {
  const _TransferSheet({required this.member, required this.fromTeamId});

  final TeamMember member;
  final int? fromTeamId;

  @override
  ConsumerState<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends ConsumerState<_TransferSheet> {
  final _reason = TextEditingController();
  int? _teamId;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('Transfer {name}', {'name': widget.member.name}),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          ref
              .watch(managerCompanyTeamsProvider)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (error, _) => TextButton(
                  onPressed: () => ref.invalidate(managerCompanyTeamsProvider),
                  child: Text(context.t('Could not load teams. Tap to retry.')),
                ),
                data: (teams) {
                  final others = [
                    for (final team in teams)
                      if (team.id != widget.fromTeamId) team,
                  ];
                  if (others.isEmpty) {
                    return Muted(context.t('There is no other team.'));
                  }
                  return DropdownButtonFormField<int>(
                    initialValue: _teamId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.t('Target team'),
                    ),
                    items: [
                      for (final team in others)
                        DropdownMenuItem(
                          value: team.id,
                          child: Text(team.name),
                        ),
                    ],
                    onChanged: (value) => setState(() => _teamId = value),
                  );
                },
              ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: context.t('Reason (optional)'),
            ),
          ),
          const SizedBox(height: 16),
          WriteBuilder(
            builder: (context, run) => FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: run == null || _teamId == null
                  ? null
                  : () => run(
                      () => ref
                          .read(managerRepositoryProvider)
                          .createTransferRequest(
                            userId: widget.member.id,
                            targetTeamId: _teamId!,
                            reason: _reason.text.trim(),
                          ),
                      onSuccess: () => Navigator.pop(context, true),
                    ),
              child: Text(context.t('Submit request')),
            ),
          ),
        ],
      ),
    );
  }
}
