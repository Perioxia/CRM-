import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/repositories/lead_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/leads/presentation/assign_dialog.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/widgets/live_refresh.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Leads with no owner: a rep claims one, a manager or md assigns it.
class UnassignedPoolScreen extends ConsumerStatefulWidget {
  const UnassignedPoolScreen({super.key});

  @override
  ConsumerState<UnassignedPoolScreen> createState() =>
      _UnassignedPoolScreenState();
}

class _UnassignedPoolScreenState extends ConsumerState<UnassignedPoolScreen> {
  late final _pool = PagedListController<Lead>(
    (skip, limit) => ref
        .read(leadRepositoryProvider)
        .getLeads(skip: skip, limit: limit, unassigned: true),
    pageSize: 50,
  );

  @override
  void dispose() {
    _pool.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(leadsRevisionProvider, (_, _) => _pool.refresh());
    final role = appRoleOf(ref.watch(authProvider).user);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Unassigned Pool'))),
      body: LiveRefresh(
        onRefresh: () {
          if (!_pool.isLoading && _pool.items.length <= _pool.pageSize) {
            _pool.refresh();
          }
        },
        child: Column(
          children: [
            ListenableBuilder(
              listenable: _pool,
              builder: (context, _) => _pool.total == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: MutedText(
                          '${context.t('Total')}: ${_pool.total}',
                        ),
                      ),
                    ),
            ),
            Expanded(
              child: PagedListView<Lead>(
                controller: _pool,
                emptyTitle: 'Pool is clear',
                emptyIcon: Icons.group_outlined,
                itemBuilder: (context, lead) =>
                    _PoolCard(key: ValueKey(lead.id), lead: lead, role: role),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PoolCard extends ConsumerWidget {
  const _PoolCard({super.key, required this.lead, required this.role});

  final Lead lead;
  final AppRole? role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = [
      lead.teamName,
      lead.phone,
      lead.source,
    ].whereType<String>().where((text) => text.isNotEmpty).join(' · ');
    return RecordCard(
      onTap: () => context.push('/leads/${lead.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lead.name, style: Theme.of(context).textTheme.titleSmall),
          if (details.isNotEmpty) MutedText(details),
          MutedText('${context.t('Created')}: ${formatDate(lead.createdAt)}'),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: role == AppRole.sales
                ? WriteBuilder(
                    builder: (context, run) => FilledButton(
                      onPressed: run == null
                          ? null
                          : () => run(
                              () => _claim(ref),
                              success: 'Lead claimed.',
                            ),
                      child: Text(context.t('Claim')),
                    ),
                  )
                : OutlinedButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => AssignLeadDialog(
                        leadId: lead.id,
                        leadName: lead.name,
                        onlyIfUnassigned: true,
                      ),
                    ),
                    child: Text(context.t('Assign')),
                  ),
          ),
        ],
      ),
    );
  }

  /// The list loads again whether or not the claim went through, so a lead a
  /// colleague took first drops out.
  Future<void> _claim(WidgetRef ref) async {
    final revision = ref.read(leadsRevisionProvider.notifier);
    try {
      await ref.read(leadRepositoryProvider).claim(lead.id);
    } finally {
      revision.bump();
    }
  }
}
