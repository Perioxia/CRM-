import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_leave.dart';
import 'package:perioxia_crm/data/repositories/leave_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class LeaveSettingsScreen extends ConsumerStatefulWidget {
  const LeaveSettingsScreen({super.key});

  @override
  ConsumerState<LeaveSettingsScreen> createState() =>
      _LeaveSettingsScreenState();
}

class _LeaveSettingsScreenState extends ConsumerState<LeaveSettingsScreen> {
  late final _leaves = PagedListController<Leave>(
    (skip, limit) =>
        ref.read(leaveRepositoryProvider).leaves(skip: skip, limit: limit),
  );

  @override
  void dispose() {
    _leaves.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _RequestSheet(),
    );
    if (sent != true || !mounted) return;
    showNote(context, context.t('Leave request submitted'));
    await _leaves.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final approver = const {'manager', 'admin', 'md'}.contains(user?.role);
    final requester =
        user?.companyId != null &&
        const {'sales', 'manager', 'purchase'}.contains(user?.role);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Leave requests'))),
      floatingActionButton: !requester
          ? null
          : FloatingActionButton.extended(
              onPressed: _request,
              icon: const Icon(Icons.add),
              label: Text(context.t('Request leave')),
            ),
      body: PagedListView<Leave>(
        controller: _leaves,
        emptyTitle: 'No leave requests yet',
        emptyIcon: Icons.event_busy_outlined,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        itemBuilder: (context, leave) => AdminCard(
          key: ValueKey(leave.id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    leave.userName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  StatusBadge(label: leave.status),
                ],
              ),
              Muted('${formatDate(leave.from)} → ${formatDate(leave.to)}'),
              if (leave.reason?.isNotEmpty ?? false) Text(leave.reason!),
              if (approver &&
                  leave.status == 'Pending' &&
                  leave.userId != user?.id)
                _decisions(context, leave),
            ],
          ),
        ),
      ),
    );
  }

  Widget _decisions(BuildContext context, Leave leave) => WriteBuilder(
    builder: (context, run) {
      Future<void> decide(String status) async {
        final approve = status == 'Approved';
        final ok = await confirmAction(
          context,
          title: context.t(approve ? 'Approve leave?' : 'Reject leave?'),
          message: context.t('{name}: {from} to {to}.', {
            'name': leave.userName,
            'from': formatDate(leave.from),
            'to': formatDate(leave.to),
          }),
          confirm: context.t(approve ? 'Approve' : 'Reject'),
          destructive: !approve,
        );
        if (!ok || !context.mounted) return;
        await run!(
          () => ref.read(leaveRepositoryProvider).decide(leave.id, status),
          success: status,
          onSuccess: _leaves.refresh,
        );
      }

      return Wrap(
        spacing: 8,
        children: [
          TextButton(
            onPressed: run == null ? null : () => decide('Approved'),
            child: Text(context.t('Approve')),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.desk.error),
            onPressed: run == null ? null : () => decide('Rejected'),
            child: Text(context.t('Reject')),
          ),
        ],
      );
    },
  );
}

/// The web's leave types; the server stores the type at the head of the reason.
const _leaveTypes = {
  'Annual': 'Annual Leave',
  'Sick': 'Sick Leave',
  'Compassionate': 'Compassionate Leave',
  'Unpaid': 'Unpaid Leave',
};

class _RequestSheet extends ConsumerStatefulWidget {
  const _RequestSheet();

  @override
  ConsumerState<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends ConsumerState<_RequestSheet> {
  final _reason = TextEditingController();
  String _type = _leaveTypes.keys.first;
  late DateTimeRange _range = DateTimeRange(
    start: DateUtils.dateOnly(DateTime.now()),
    end: DateUtils.dateOnly(DateTime.now()),
  );

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final year = DateTime.now().year;
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(year - 1),
      lastDate: DateTime(year + 2, 12, 31),
      initialDateRange: _range,
    );
    if (range != null && mounted) setState(() => _range = range);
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
            context.t('New leave request'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Picker<String>(
            label: 'Leave Type',
            value: _type,
            options: _leaveTypes,
            onChanged: (value) => setState(() => _type = value),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${formatDate(_range.start)} → ${formatDate(_range.end)}',
            ),
            subtitle: Text(context.t('Change dates')),
            trailing: const Icon(Icons.date_range),
            onTap: _pick,
          ),
          TextField(
            controller: _reason,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: context.t('Reason (optional)'),
            ),
          ),
          const SizedBox(height: 16),
          WriteButton(
            label: 'Submit request',
            write: () => ref
                .read(leaveRepositoryProvider)
                .request(
                  from: _range.start,
                  to: _range.end,
                  reason: _reason.text.trim().isEmpty
                      ? _type
                      : '$_type: ${_reason.text.trim()}',
                ),
            onSuccess: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
  }
}
