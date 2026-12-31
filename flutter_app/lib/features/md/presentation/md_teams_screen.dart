import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class MdTeamsScreen extends ConsumerWidget {
  const MdTeamsScreen({super.key});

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
          onRefresh: () => ref.refresh(mdTeamsProvider.future),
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
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Muted(
                        context.t('Manager: {name}', {
                          'name': context.t(team.manager),
                        }),
                      ),
                      const SizedBox(height: 8),
                      InfoRow(context.t('Sales members'), '${team.salesCount}'),
                      InfoRow(context.t('Leads'), '${team.leads}'),
                      InfoRow(context.t('Converted'), '${team.converted}'),
                      InfoRow(context.t('Win rate'), '${team.conversionRate}%'),
                      InfoRow(
                        context.t('Paid revenue'),
                        formatInr(team.revenue),
                      ),
                      InfoRow(context.t('Orders'), '${team.orders}'),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          context.t('{count} members', {
                            'count': team.members.length,
                          }),
                        ),
                        children: [
                          for (final member in team.members)
                            InfoRow(
                              member.name,
                              context.t(roleLabel(member.role)),
                            ),
                        ],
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
