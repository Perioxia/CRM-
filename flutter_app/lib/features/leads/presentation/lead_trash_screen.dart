import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/repositories/lead_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/leads/lead_rules.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/empty_state.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class LeadTrashScreen extends ConsumerWidget {
  const LeadTrashScreen({super.key});

  /// How many deleted leads the server lists.
  static const _serverLimit = 200;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = appRoleOf(ref.watch(authProvider).user);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Lead trash'))),
      body: !canSeeLeadTrash(role)
          ? EmptyState(
              icon: Icons.lock_outline,
              title: context.t('You do not have permission to do this.'),
            )
          : AsyncView<List<TrashedLead>>(
              value: ref.watch(leadTrashProvider),
              onRetry: () => ref.invalidate(leadTrashProvider),
              isEmpty: (rows) => rows.isEmpty,
              emptyTitle: 'Trash is empty.',
              emptyIcon: Icons.delete_outline,
              data: (rows) => RefreshIndicator(
                onRefresh: () async => ref.invalidate(leadTrashProvider),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final lead in rows)
                      _TrashCard(
                        key: ValueKey(lead.id),
                        lead: lead,
                        canPurge: canPurgeLeads(role),
                      ),
                    if (rows.length >= _serverLimit)
                      MutedText(
                        context.t('Showing the 200 most recently deleted.'),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _TrashCard extends ConsumerWidget {
  const _TrashCard({super.key, required this.lead, required this.canPurge});

  final TrashedLead lead;
  final bool canPurge;

  Future<void> _run(WidgetRef ref, Future<void> Function() write) async {
    final container = ProviderScope.containerOf(ref.context, listen: false);
    try {
      await write();
    } finally {
      container.invalidate(leadTrashProvider);
      container.read(leadsRevisionProvider.notifier).bump();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contact = [
      lead.email,
      lead.phone,
    ].whereType<String>().where((text) => text.isNotEmpty).join(' · ');
    return RecordCard(
      child: WriteBuilder(
        builder: (context, run) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(lead.name, style: Theme.of(context).textTheme.titleSmall),
            MutedText(contact.isEmpty ? context.t('No contact') : contact),
            MutedText(
              context.t('Deleted {date}', {
                'date': formatDateTime(lead.deletedAt),
              }),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (canPurge)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: context.desk.error,
                      ),
                      onPressed: run == null
                          ? null
                          : () async {
                              final yes = await confirmAction(
                                context,
                                title: context.t('Delete forever'),
                                message: context.t(
                                  'Permanently delete {name}? This cannot be undone.',
                                  {'name': lead.name},
                                ),
                                confirm: context.t('Delete forever'),
                                destructive: true,
                              );
                              if (!yes) return;
                              await run(
                                () => _run(
                                  ref,
                                  () => ref
                                      .read(leadRepositoryProvider)
                                      .purge(lead.id),
                                ),
                                success: 'Lead permanently deleted',
                              );
                            },
                      child: Text(context.t('Delete forever')),
                    ),
                  OutlinedButton(
                    onPressed: run == null
                        ? null
                        : () => run(
                            () => _run(
                              ref,
                              () => ref
                                  .read(leadRepositoryProvider)
                                  .restore(lead.id),
                            ),
                            success: 'Lead restored',
                          ),
                    child: Text(context.t('Restore')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
