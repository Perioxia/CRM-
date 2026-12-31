import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/repositories/md_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class MdEmployeeDetailScreen extends ConsumerWidget {
  const MdEmployeeDetailScreen({super.key, required this.userId});

  final int userId;

  Future<void> _transfer(BuildContext context, MdEmployee person) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TransferSheet(person: person),
    );
    if (sent == true && context.mounted) {
      showNote(context, context.t('Transfer request sent to your admin'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Employee'))),
      body: AsyncView<MdEmployeeDetail>(
        value: ref.watch(mdEmployeeDetailProvider(userId)),
        onRetry: () => ref.invalidate(mdEmployeeDetailProvider(userId)),
        data: (detail) {
          final person = detail.employee;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                person.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Muted(person.email),
              const SizedBox(height: 12),
              InfoRow(context.t('Employee ID'), person.code),
              InfoRow(context.t('Role'), context.t(roleLabel(person.role))),
              InfoRow(context.t('Team'), person.team ?? '—'),
              InfoRow(
                context.t('Status'),
                context.t(statusLabel(person.status)),
              ),
              InfoRow(context.t('Phone'), detail.phone ?? '—'),
              SectionTitle(context.t('Performance')),
              InfoRow(context.t('Assigned leads'), '${detail.leads}'),
              InfoRow(context.t('Converted'), '${detail.converted}'),
              if (person.team != null) ...[
                SectionTitle(context.t('Team context')),
                InfoRow(context.t('Team leads'), '${detail.teamLeads}'),
                InfoRow(context.t('Converted'), '${detail.teamConverted}'),
                InfoRow(
                  context.t('Average leads per member'),
                  '${detail.teamAverage}',
                ),
              ],
              if (person.role == 'sales' || person.role == 'manager') ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: () => _transfer(context, person),
                  icon: const Icon(Icons.swap_horiz),
                  label: Text(context.t('Request transfer')),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TransferSheet extends ConsumerStatefulWidget {
  const _TransferSheet({required this.person});

  final MdEmployee person;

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
            context.t('Transfer {name}', {'name': widget.person.name}),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          ref
              .watch(mdTeamsProvider)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (error, _) => TextButton(
                  onPressed: () => ref.invalidate(mdTeamsProvider),
                  child: Text(context.t('Could not load teams. Tap to retry.')),
                ),
                data: (teams) => DropdownButtonFormField<int>(
                  initialValue: _teamId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.t('Target team'),
                  ),
                  items: [
                    for (final team in teams)
                      if (team.name != widget.person.team)
                        DropdownMenuItem(
                          value: team.id,
                          child: Text(team.name),
                        ),
                  ],
                  onChanged: (value) => setState(() => _teamId = value),
                ),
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
                          .read(mdRepositoryProvider)
                          .requestTransfer(
                            userId: widget.person.id,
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
