import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class AdminHierarchyScreen extends ConsumerWidget {
  const AdminHierarchyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Hierarchy'))),
      body: AsyncView<List<AdminTeamDetail>>(
        value: ref.watch(companyAdminHierarchyProvider),
        onRetry: () => ref.invalidate(companyAdminHierarchyProvider),
        isEmpty: (teams) => teams.isEmpty,
        emptyTitle: 'No teams yet',
        emptyIcon: Icons.account_tree_outlined,
        data: (teams) => RefreshIndicator(
          onRefresh: () => ref.refresh(companyAdminHierarchyProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              StatGrid([
                (context.t('Teams'), '${teams.length}'),
                (
                  context.t('Managers'),
                  '${teams.where((t) => t.managerName != null).length}',
                ),
                (
                  context.t('Members'),
                  '${teams.fold(0, (sum, t) => sum + t.members.length)}',
                ),
              ]),
              const SizedBox(height: 12),
              for (final team in teams)
                _Team(key: ValueKey(team.id), team: team, teams: teams),
            ],
          ),
        ),
      ),
    );
  }
}

class _Team extends ConsumerWidget {
  const _Team({super.key, required this.team, required this.teams});

  final AdminTeamDetail team;
  final List<AdminTeamDetail> teams;

  /// Joins the new team before leaving this one, so a refusal leaves the person
  /// where they were.
  Future<void> _reassign(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    TeamPerson member,
  ) async {
    final choice = await showDialog<({AdminTeamDetail team, int? managerId})>(
      context: context,
      builder: (_) => _ReassignDialog(
        member: member.name,
        from: team.name,
        allTeams: teams,
        targets: [
          for (final other in teams)
            if (other.id != team.id) other,
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    final repo = ref.read(companyAdminRepositoryProvider);
    void reload() => ref.invalidate(companyAdminHierarchyProvider);
    await run(
      () async {
        try {
          await repo.addTeamMember(choice.team.id, member.id);
          await repo.removeTeamMember(team.id, member.id);
          if (choice.managerId != null) {
            await repo.setManagerOf(
              member.id,
              teamId: choice.team.id,
              managerId: choice.managerId,
            );
          }
        } catch (_) {
          reload();
          rethrow;
        }
      },
      success: 'Member reassigned',
      onSuccess: reload,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    clipBehavior: Clip.antiAlias,
    child: WriteBuilder(
      builder: (context, run) => ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        title: Text(
          team.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Muted(
              team.managerName == null
                  ? context.t('No manager')
                  : context.t('Manager: {name}', {'name': team.managerName}),
            ),
            Muted(context.t('{count} members', {'count': team.memberCount})),
          ],
        ),
        children: [
          for (final member in team.members)
            ListTile(
              title: Text(member.name),
              subtitle: Text(context.t(roleLabel(member.role))),
              trailing: teams.length < 2
                  ? null
                  : IconButton(
                      tooltip: context.t('Reassign {name}', {
                        'name': member.name,
                      }),
                      icon: const Icon(Icons.swap_horiz),
                      onPressed: run == null
                          ? null
                          : () => _reassign(context, ref, run, member),
                    ),
            ),
        ],
      ),
    ),
  );
}

class _ReassignDialog extends StatefulWidget {
  const _ReassignDialog({
    required this.member,
    required this.from,
    required this.allTeams,
    required this.targets,
  });

  final String member;
  final String from;
  final List<AdminTeamDetail> allTeams;
  final List<AdminTeamDetail> targets;

  @override
  State<_ReassignDialog> createState() => _ReassignDialogState();
}

class _ReassignDialogState extends State<_ReassignDialog> {
  AdminTeamDetail? _target;
  int? _managerId;

  Map<int?, String> _managerOptions(BuildContext context) {
    final options = <int?, String>{null: context.t('None')};
    for (final team in widget.allTeams) {
      if (team.managerId != null && team.managerName != null) {
        options.putIfAbsent(team.managerId, () => team.managerName!);
      }
    }
    return options;
  }

  @override
  Widget build(BuildContext context) {
    final target = _target;
    return AlertDialog(
      scrollable: true,
      title: Text(context.t('Reassign Member')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('Move {name} from {team} to another team.', {
              'name': widget.member,
              'team': widget.from,
            }),
          ),
          const SizedBox(height: 12),
          Picker<int?>(
            label: 'Target Team',
            value: target?.id,
            translate: false,
            options: {
              null: context.t('Select team'),
              for (final team in widget.targets) team.id: team.name,
            },
            onChanged: (id) => setState(() {
              _target = widget.targets
                  .where((team) => team.id == id)
                  .firstOrNull;
              _managerId = _target?.managerId;
            }),
          ),
          const SizedBox(height: 12),
          Picker<int?>(
            label: 'Reporting manager',
            value: _managerId,
            translate: false,
            options: _managerOptions(context),
            onChanged: (id) => setState(() => _managerId = id),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('Cancel')),
        ),
        FilledButton(
          onPressed: target == null
              ? null
              : () => Navigator.pop(context, (
                  team: target,
                  managerId: _managerId,
                )),
          child: Text(context.t('Reassign')),
        ),
      ],
    );
  }
}
