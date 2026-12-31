import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/data/models/admin_manager.dart';
import 'package:perioxia_crm/data/repositories/manager_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/manager/providers/manager_dashboard_provider.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

/// The server matches a status exactly, and leads still being worked carry
/// several, so there is no "Active" tab.
const _statuses = <String?>[null, 'Converted', 'Lost'];

class ManagerLeadsListScreen extends ConsumerStatefulWidget {
  const ManagerLeadsListScreen({super.key});

  @override
  ConsumerState<ManagerLeadsListScreen> createState() =>
      _ManagerLeadsListScreenState();
}

class _ManagerLeadsListScreenState
    extends ConsumerState<ManagerLeadsListScreen> {
  String? _status;
  int? _memberId;
  String _search = '';

  late final _leads = PagedListController<TeamLead>(
    (skip, limit) => ref
        .read(managerRepositoryProvider)
        .leads(
          skip: skip,
          limit: limit,
          status: _status,
          memberId: _memberId,
          search: _search,
        ),
  );

  @override
  void dispose() {
    _leads.dispose();
    super.dispose();
  }

  void _filter(VoidCallback change) {
    setState(change);
    _leads.reload();
  }

  Future<void> _reassign(TeamLead lead) async {
    final moved = await showDialog<bool>(
      context: context,
      builder: (_) => _ReassignDialog(lead: lead),
    );
    if (moved != true || !mounted) return;
    showNote(context, context.t('Lead reassigned'));
    await _leads.refresh();
  }

  Future<void> _open(int id) async {
    await context.push('/leads/$id');
    if (mounted) await _leads.refresh();
  }

  Widget _repFilter() => ref
      .watch(managerRosterProvider)
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => TextButton(
          onPressed: () => ref.invalidate(managerRosterProvider),
          child: Text(context.t('Could not load your team. Tap to retry.')),
        ),
        data: (roster) => DropdownButtonFormField<int?>(
          key: ValueKey((_memberId, _search.isEmpty)),
          initialValue: _memberId,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: context.t('Filter by rep'),
            isDense: true,
          ),
          items: [
            DropdownMenuItem<int?>(child: Text(context.t('All reps'))),
            for (final member in roster)
              DropdownMenuItem<int?>(
                value: member.id,
                child: Text(member.name),
              ),
          ],
          onChanged: _search.isEmpty
              ? (value) => _filter(() => _memberId = value)
              : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    ref.listen(dataScopeProvider, (_, _) => setState(() => _memberId = null));
    return DefaultTabController(
      length: _statuses.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.t('Team Leads')),
          bottom: TabBar(
            onTap: (index) {
              if (_statuses[index] != _status) {
                _filter(() => _status = _statuses[index]);
              }
            },
            tabs: [
              for (final status in _statuses)
                Tab(text: context.t(status ?? 'All')),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                children: [
                  SearchField(
                    hint: 'Search name, company, email or phone',
                    onChanged: (value) => _filter(() {
                      _search = value;
                      if (value.isNotEmpty) _memberId = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  _repFilter(),
                ],
              ),
            ),
            Expanded(
              child: PagedListView<TeamLead>(
                controller: _leads,
                emptyTitle: 'No leads',
                emptyIcon: Icons.people_outline,
                itemBuilder: (context, lead) => AdminCard(
                  onTap: () => _open(lead.id),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lead.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (lead.company != null) Muted(lead.company!),
                            Muted(
                              context.t('Rep: {name}', {
                                'name': lead.owner ?? context.t('Unassigned'),
                              }),
                            ),
                            const SizedBox(height: 4),
                            StatusBadge(label: lead.status),
                          ],
                        ),
                      ),
                      if (lead.status != 'Converted')
                        IconButton(
                          tooltip: context.t('Reassign {name}', {
                            'name': lead.name,
                          }),
                          icon: const Icon(Icons.swap_horiz),
                          onPressed: () => _reassign(lead),
                        ),
                    ],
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

class _ReassignDialog extends ConsumerStatefulWidget {
  const _ReassignDialog({required this.lead});

  final TeamLead lead;

  @override
  ConsumerState<_ReassignDialog> createState() => _ReassignDialogState();
}

class _ReassignDialogState extends ConsumerState<_ReassignDialog> {
  int? _memberId;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(context.t('Reassign {name}', {'name': widget.lead.name})),
      content: SizedBox(
        width: double.maxFinite,
        child: ref
            .watch(managerRosterProvider)
            .when(
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => TextButton(
                onPressed: () => ref.invalidate(managerRosterProvider),
                child: Text(
                  context.t('Could not load your team. Tap to retry.'),
                ),
              ),
              data: (roster) => DropdownButtonFormField<int>(
                initialValue: _memberId,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.t('New rep')),
                items: [
                  for (final member in roster)
                    if (member.id != widget.lead.ownerId)
                      DropdownMenuItem(
                        value: member.id,
                        child: Text(member.name),
                      ),
                ],
                onChanged: (value) => setState(() => _memberId = value),
              ),
            ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('Cancel')),
        ),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            onPressed: run == null || _memberId == null
                ? null
                : () => run(
                    () => ref
                        .read(managerRepositoryProvider)
                        .reassignLead(widget.lead.id, _memberId!),
                    onSuccess: () => Navigator.pop(context, true),
                  ),
            child: Text(context.t('Reassign')),
          ),
        ),
      ],
    );
  }
}
