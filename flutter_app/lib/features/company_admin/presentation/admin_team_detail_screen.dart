import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

class AdminTeamDetailScreen extends ConsumerWidget {
  const AdminTeamDetailScreen({super.key, required this.teamId});

  final int teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Team'))),
      body: AsyncView<AdminTeamDetail>(
        value: ref.watch(companyAdminTeamDetailProvider(teamId)),
        onRetry: () => ref.invalidate(companyAdminTeamDetailProvider(teamId)),
        data: (team) => _TeamBody(team: team),
      ),
    );
  }
}

class _TeamBody extends ConsumerWidget {
  const _TeamBody({required this.team});

  final AdminTeamDetail team;

  CompanyAdminRepository _repo(WidgetRef ref) =>
      ref.read(companyAdminRepositoryProvider);

  void _reload(WidgetRef ref) =>
      ref.invalidate(companyAdminTeamDetailProvider(team.id));

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final name = await askWithNote(
      context,
      title: context.t('Rename team'),
      message: context.t('Current name: {name}', {'name': team.name}),
      confirm: context.t('Save'),
      hint: context.t('Team name'),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    await run(
      () => _repo(ref).renameTeam(team.id, name),
      success: 'Saved',
      onSuccess: () => _reload(ref),
    );
  }

  Future<List<AdminUser>?> _pick(
    BuildContext context, {
    String? role,
    bool many = false,
  }) => showModalBottomSheet<List<AdminUser>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PersonPicker(
      role: role,
      many: many,
      memberIds: {for (final member in team.members) member.id},
    ),
  );

  Future<void> _addPeople(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run, {
    String? role,
  }) async {
    final people = await _pick(context, role: role, many: role == null);
    if (people == null || !context.mounted) return;
    final ok = await confirmAction(
      context,
      title: context.t('Add to team?'),
      message: context.t('Add {name} to {team}?', {
        'name': people.map((person) => person.name).join(', '),
        'team': team.name,
      }),
      confirm: context.t('Add'),
    );
    if (!ok || !context.mounted) return;
    var reply = '';
    await run(
      () async {
        try {
          for (final person in people) {
            reply = await _repo(ref).addTeamMember(team.id, person.id);
          }
        } catch (_) {
          // Some may have been added before the refusal.
          _reload(ref);
          rethrow;
        }
      },
      onSuccess: () {
        showNote(context, reply);
        _reload(ref);
      },
    );
  }

  /// A team takes one manager, so the current one leaves before the new one
  /// joins.
  Future<void> _changeManager(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final picked = await _pick(context, role: 'manager');
    if (picked == null || !context.mounted) return;
    final next = picked.single;
    final ok = await confirmAction(
      context,
      title: context.t('Change manager?'),
      message: context.t(
        '{next} replaces {current} as manager of {team}. {current} leaves the team.',
        {'next': next.name, 'current': team.managerName, 'team': team.name},
      ),
      confirm: context.t('Change'),
    );
    if (!ok || !context.mounted) return;
    await run(
      () async {
        await _repo(ref).removeTeamMember(team.id, team.managerId!);
        try {
          await _repo(ref).addTeamMember(team.id, next.id);
        } catch (_) {
          _reload(ref);
          rethrow;
        }
      },
      success: 'Manager changed',
      onSuccess: () => _reload(ref),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    TeamPerson member,
  ) async {
    final ok = await confirmAction(
      context,
      title: context.t('Remove from team?'),
      message: context.t('Remove {name} from {team}?', {
        'name': member.name,
        'team': team.name,
      }),
      confirm: context.t('Remove'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await run(
      () => _repo(ref).removeTeamMember(team.id, member.id),
      success: 'Removed from team',
      onSuccess: () => _reload(ref),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final ok = await confirmAction(
      context,
      title: context.t('Delete team?'),
      message: context.t(
        'Delete {team}? Its {count} members leave it, and its leads and clients are left without a team.',
        {'team': team.name, 'count': team.memberCount},
      ),
      confirm: context.t('Delete'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await run(
      () => _repo(ref).deleteTeam(team.id),
      success: 'Team deleted',
      onSuccess: context.pop,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WriteBuilder(
      builder: (context, run) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  team.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: context.t('Rename team'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: run == null
                    ? null
                    : () => _rename(context, ref, run),
              ),
            ],
          ),
          Muted(context.t('{count} members', {'count': team.memberCount})),
          const SizedBox(height: 8),
          if (team.managerName != null) ...[
            Text(
              context.t('Manager: {name}', {'name': team.managerName}),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            OutlinedButton.icon(
              onPressed: run == null
                  ? null
                  : () => _changeManager(context, ref, run),
              icon: const Icon(Icons.manage_accounts_outlined),
              label: Text(context.t('Change manager')),
            ),
          ] else
            OutlinedButton.icon(
              onPressed: run == null
                  ? null
                  : () => _addPeople(context, ref, run, role: 'manager'),
              icon: const Icon(Icons.manage_accounts_outlined),
              label: Text(context.t('Assign manager')),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: run == null ? null : () => _addPeople(context, ref, run),
            icon: const Icon(Icons.person_add_outlined),
            label: Text(context.t('Add member')),
          ),
          SectionTitle(context.t('Members')),
          if (team.members.isEmpty) Muted(context.t('No members yet')),
          for (final member in team.members)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(member.name),
              subtitle: Text(context.t(roleLabel(member.role))),
              trailing: IconButton(
                tooltip: context.t('Remove {name}', {'name': member.name}),
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: run == null
                    ? null
                    : () => _remove(context, ref, run, member),
              ),
            ),
          const SizedBox(height: 24),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: context.desk.error,
              minimumSize: const Size(64, 48),
            ),
            onPressed: run == null ? null : () => _delete(context, ref, run),
            child: Text(context.t('Delete team')),
          ),
        ],
      ),
    );
  }
}

/// Active people to add, searched on the server.
class _PersonPicker extends ConsumerStatefulWidget {
  const _PersonPicker({required this.memberIds, required this.many, this.role});

  final Set<int> memberIds;
  final String? role;

  /// Ticks several people; otherwise a tap picks one.
  final bool many;

  @override
  ConsumerState<_PersonPicker> createState() => _PersonPickerState();
}

class _PersonPickerState extends ConsumerState<_PersonPicker> {
  String _search = '';
  final _chosen = <int, AdminUser>{};
  late final _people = PagedListController<AdminUser>(
    (skip, limit) => ref
        .read(companyAdminRepositoryProvider)
        .users(
          skip: skip,
          limit: limit,
          status: 'active',
          role: widget.role,
          search: _search,
        ),
  );

  @override
  void dispose() {
    _people.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: media.size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: SearchField(
                hint: 'Search name or email',
                onChanged: (value) {
                  _search = value;
                  _people.reload();
                },
              ),
            ),
            Expanded(
              child: PagedListView<AdminUser>(
                controller: _people,
                emptyTitle: 'No users found',
                itemBuilder: (context, person) {
                  final member = widget.memberIds.contains(person.id);
                  final title = Text(person.name);
                  final subtitle = Text(
                    [
                      context.t(roleLabel(person.role)),
                      person.email,
                      if (member) context.t('Already a member'),
                    ].join(' · '),
                  );
                  if (!widget.many) {
                    return ListTile(
                      enabled: !member,
                      title: title,
                      subtitle: subtitle,
                      onTap: () => Navigator.pop(context, [person]),
                    );
                  }
                  return CheckboxListTile(
                    enabled: !member,
                    title: title,
                    subtitle: subtitle,
                    value: _chosen.containsKey(person.id),
                    onChanged: (chosen) => setState(
                      () => chosen!
                          ? _chosen[person.id] = person
                          : _chosen.remove(person.id),
                    ),
                  );
                },
              ),
            ),
            if (widget.many)
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 48),
                    ),
                    onPressed: _chosen.isEmpty
                        ? null
                        : () => Navigator.pop(context, _chosen.values.toList()),
                    child: Text(
                      context.t('Add {count}', {'count': _chosen.length}),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
