import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

const _actions = [
  'user_updated',
  'user_activated',
  'user_approved',
  'user_rejected',
  'user_disabled',
  'user_deleted',
  'user_transferred',
  'team_created',
  'team_updated',
  'team_deleted',
  'team_member_added',
  'team_member_removed',
  'invite_created',
  'invite_resent',
  'invite_cancelled',
  'settings_updated',
];

String _words(String action) => statusLabel(action.replaceAll('_', ' '));

class AdminAuditLogScreen extends ConsumerStatefulWidget {
  const AdminAuditLogScreen({super.key});

  @override
  ConsumerState<AdminAuditLogScreen> createState() =>
      _AdminAuditLogScreenState();
}

class _AdminAuditLogScreenState extends ConsumerState<AdminAuditLogScreen> {
  int _days = 30;
  String? _action;
  String _search = '';

  late final _log = PagedListController<AuditEntry>((skip, limit) {
    final repo = ref.read(companyAdminRepositoryProvider);
    Future<PageResult<AuditEntry>> page(int skip, int limit) =>
        repo.auditLog(skip: skip, limit: limit, days: _days, action: _action);
    if (_search.isEmpty) return page(skip, limit);
    final needle = _search.toLowerCase();
    return everyMatch(
      page,
      (entry) =>
          entry.entity.toLowerCase().contains(needle) ||
          entry.admin.toLowerCase().contains(needle),
    );
  });

  @override
  void dispose() {
    _log.dispose();
    super.dispose();
  }

  void _filter(VoidCallback change) {
    setState(change);
    _log.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Audit Logs'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SearchField(
              hint: 'Search by entity or admin',
              onChanged: (value) => _filter(() => _search = value),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _days,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.t('Period'),
                      isDense: true,
                    ),
                    items: [
                      for (final days in const [7, 14, 30, 90])
                        DropdownMenuItem(
                          value: days,
                          child: Text(
                            context.t('Last {days} days', {'days': days}),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => _filter(() => _days = value!),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    initialValue: _action,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.t('Action'),
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem<String?>(child: Text(context.t('All'))),
                      for (final action in _actions)
                        DropdownMenuItem<String?>(
                          value: action,
                          child: Text(
                            context.t(_words(action)),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => _filter(() => _action = value),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PagedListView<AuditEntry>(
              controller: _log,
              emptyTitle: 'No entries in this period',
              emptyIcon: Icons.history,
              itemBuilder: (context, entry) => AdminCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t(_words(entry.action)),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(entry.entity),
                    Muted('${entry.admin} · ${formatDateTime(entry.time)}'),
                    if (entry.before != null)
                      Muted(
                        context.t('Before: {value}', {'value': entry.before}),
                      ),
                    if (entry.after != null)
                      Muted(
                        context.t('After: {value}', {'value': entry.after}),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
