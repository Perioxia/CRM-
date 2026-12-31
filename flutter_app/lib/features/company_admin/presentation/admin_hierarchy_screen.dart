import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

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
              for (final team in teams)
                AdminCard(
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
                        context.t('{count} members', {
                          'count': team.memberCount,
                        }),
                      ),
                      for (final member in team.members)
                        Padding(
                          padding: const EdgeInsets.only(left: 16, top: 6),
                          child: Text(
                            '${member.name} · ${context.t(roleLabel(member.role))}',
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
