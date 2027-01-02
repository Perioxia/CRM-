import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/repositories/lead_repository.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/imports/presentation/csv_import_screen.dart';
import 'package:perioxia_crm/features/imports/presentation/import_menu.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_form_sheet.dart';
import 'package:perioxia_crm/features/leads/lead_rules.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/sheets/create_lead_sheet.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/live_refresh.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

enum _Ownership { claimed, open, all }

class LeadsListScreen extends ConsumerStatefulWidget {
  const LeadsListScreen({super.key});

  @override
  ConsumerState<LeadsListScreen> createState() => _LeadsListScreenState();
}

class _LeadsListScreenState extends ConsumerState<LeadsListScreen> {
  late final _leads = PagedListController<Lead>(_fetch, pageSize: 50);
  _Ownership _ownership = _Ownership.claimed;
  String _status = '';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _syncLeadSheet();
  }

  /// As on the web, opening the list pulls fresh rows of the lead sheet.
  Future<void> _syncLeadSheet() async {
    final role = appRoleOf(ref.read(authProvider).user);
    if (role != AppRole.md && role != AppRole.admin) return;
    try {
      final created = await ref
          .read(recordToolsRepositoryProvider)
          .syncStaleLeadSheet();
      if (created > 0 && mounted) await _leads.refresh();
    } catch (error) {
      // A private sheet or a missing link does not block the leads list.
      debugPrint('Lead sheet sync failed: ${error.runtimeType}');
    }
  }

  /// Only the first page can be reloaded without losing the reader's place.
  void _liveRefresh() {
    if (!_leads.isLoading && _leads.items.length <= _leads.pageSize) {
      _leads.refresh();
    }
  }

  Future<PageResult<Lead>> _fetch(int skip, int limit) => ref
      .read(leadRepositoryProvider)
      .getLeads(
        skip: skip,
        limit: limit,
        claimed: _ownership == _Ownership.claimed,
        unassigned: _ownership == _Ownership.open,
        search: _search,
        status: _status.isEmpty ? null : _status,
      );

  void _filter(VoidCallback change) {
    setState(change);
    _leads.reload();
  }

  @override
  void dispose() {
    _leads.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(leadsRevisionProvider, (_, _) => _leads.refresh());
    final role = appRoleOf(ref.watch(authProvider).user);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Leads')),
        actions: [
          IconButton(
            tooltip: context.t('Unassigned Pool'),
            icon: const Icon(Icons.group_add_outlined),
            onPressed: () => context.push('/leads/unassigned'),
          ),
          if (canSeeLeadTrash(role))
            IconButton(
              tooltip: context.t('Trash'),
              icon: const Icon(Icons.delete_outline),
              onPressed: () => context.push('/leads/trash'),
            ),
          ImportMenuButton(
            kind: ImportKind.leads,
            onChanged: _leads.refresh,
            first: [
              (
                label: 'Website form',
                onTap: () => showSheet(context, const LeadFormSheet()),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: context.t('Add Lead'),
        onPressed: () {
          final currentUserId = ref.read(authProvider).user?.id;
          showSheet(
            context,
            CreateLeadSheet(
              onCreated: (ownerId) {
                if (!mounted) return;
                final target = ownerId == null
                    ? _Ownership.open
                    : (currentUserId != null && ownerId == currentUserId)
                    ? _Ownership.claimed
                    : _Ownership.all;
                if (_ownership != target) {
                  _filter(() => _ownership = target);
                }
              },
            ),
          );
        },
        child: const Icon(Icons.add),
      ),
      body: LiveRefresh(
        onRefresh: _liveRefresh,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: SearchField(
                      hint: 'Search leads...',
                      onChanged: (value) => _filter(() => _search = value),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: context.t('Filter by status'),
                    icon: Icon(
                      Icons.filter_list,
                      color: _status.isEmpty ? null : context.desk.accent,
                    ),
                    initialValue: _status,
                    onSelected: (value) => _filter(() => _status = value),
                    itemBuilder: (_) => [
                      // No "Active": the server matches a status exactly, and working
                      // leads may still carry New, Contacted and the like.
                      for (final (value, label) in const [
                        ('', 'All statuses'),
                        ('Converted', 'Converted'),
                        ('Lost', 'Lost'),
                      ])
                        PopupMenuItem(
                          value: value,
                          child: Text(context.t(label)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            ChipBar<_Ownership>(
              options: const [
                (_Ownership.claimed, 'Claimed'),
                (_Ownership.open, 'Open'),
                (_Ownership.all, 'All Leads'),
              ],
              selected: _ownership,
              onSelected: (value) => _filter(() => _ownership = value),
            ),
            if (_status.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    label: Text(context.t(_status)),
                    onDeleted: () => _filter(() => _status = ''),
                    deleteButtonTooltipMessage: context.t('Clear'),
                  ),
                ),
              ),
            ListTotal(list: _leads, label: 'Leads'),
            Expanded(
              child: PagedListView<Lead>(
                controller: _leads,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                emptyTitle: 'No leads found in this view.',
                emptyIcon: Icons.person_search,
                itemBuilder: (context, lead) => _LeadCard(
                  key: ValueKey(lead.id),
                  lead: lead,
                  showOwner: role != AppRole.sales,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadCard extends StatelessWidget {
  const _LeadCard({super.key, required this.lead, required this.showOwner});

  final Lead lead;
  final bool showOwner;

  /// The web list's "Next step" column.
  (String, Color)? _signal(BuildContext context, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final next = lead.nextTask;
    if (next != null) {
      final day = DateTime(next.year, next.month, next.day);
      if (day.isBefore(today)) {
        return (context.t('Follow-up overdue'), context.desk.error);
      }
      if (day == today) {
        return (context.t('Follow-up today'), context.desk.success);
      }
    }
    final responded = lead.lastResponseAt;
    if (responded != null) {
      return (
        context.t('Responded {date}', {'date': formatDate(responded)}),
        context.desk.info,
      );
    }
    final contacted = lead.lastContactedAt;
    if (contacted == null) return null;
    final days = now.difference(contacted).inDays;
    if (days > 2) {
      return (context.t('Awaiting response'), context.desk.warning);
    }
    return (
      days == 0
          ? context.t('Contacted today')
          : context.t('Contacted {count} days ago', {'count': days}),
      context.desk.textSecondary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final signal = _signal(context, DateTime.now());
    final owner = lead.assignedToName;
    return RecordCard(
      onTap: () => context.push('/leads/${lead.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  lead.name,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              LeadStatusBadge(lead.status),
            ],
          ),
          if (lead.company != null && lead.company!.isNotEmpty)
            MutedText(lead.company!),
          if (showOwner && owner != null)
            MutedText('${context.t('Owner')}: $owner'),
          if (lead.assignedToId == null)
            MutedText(context.t('Open to Anyone'), color: context.desk.warning),
          if (signal != null) MutedText(signal.$1, color: signal.$2),
        ],
      ),
    );
  }
}
