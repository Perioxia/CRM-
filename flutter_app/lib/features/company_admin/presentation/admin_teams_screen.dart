import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class AdminTeamsScreen extends ConsumerStatefulWidget {
  const AdminTeamsScreen({super.key});

  @override
  ConsumerState<AdminTeamsScreen> createState() => _AdminTeamsScreenState();
}

class _AdminTeamsScreenState extends ConsumerState<AdminTeamsScreen> {
  late final _teams = PagedListController<AdminTeam>(
    (skip, limit) => ref
        .read(companyAdminRepositoryProvider)
        .teams(skip: skip, limit: limit),
  );

  @override
  void dispose() {
    _teams.dispose();
    super.dispose();
  }

  void _reload() {
    ref.invalidate(companyAdminTeamListProvider);
    _teams.refresh();
  }

  Future<void> _create() async {
    final name = await askWithNote(
      context,
      title: context.t('New team'),
      message: context.t('Team names must be unique in your company.'),
      confirm: context.t('Create'),
      hint: context.t('Team name'),
    );
    if (name == null || name.isEmpty || !mounted) return;
    final created = await runWrite(
      context,
      () => ref.read(companyAdminRepositoryProvider).createTeam(name),
      success: 'Team created',
    );
    if (created && mounted) _reload();
  }

  Future<void> _open(int id) async {
    await context.push('/admin-teams/$id');
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Teams'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: Text(context.t('New team')),
      ),
      body: PagedListView<AdminTeam>(
        controller: _teams,
        emptyTitle: 'No teams yet',
        emptyIcon: Icons.groups_outlined,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        itemBuilder: (context, team) => AdminCard(
          onTap: () => _open(team.id),
          child: Row(
            children: [
              Icon(Icons.groups_outlined, color: context.desk.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      team.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Muted(
                      team.managerName == null
                          ? context.t('No manager')
                          : context.t('Manager: {name}', {
                              'name': team.managerName,
                            }),
                    ),
                    Muted(
                      context.t('{count} members', {'count': team.memberCount}),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
