import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/features/approvals/presentation/sales_approval_list.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

int _approvalTabIndex(String? tab) => switch (tab?.toLowerCase()) {
  'transfers' => 1,
  'quotes' => 2,
  'deals' => 3,
  _ => 0,
};

class AdminApprovalsScreen extends ConsumerStatefulWidget {
  const AdminApprovalsScreen({super.key, this.tab});

  /// `transfers`, `quotes`, or `deals`, from a notification link.
  final String? tab;

  @override
  ConsumerState<AdminApprovalsScreen> createState() =>
      _AdminApprovalsScreenState();
}

class _AdminApprovalsScreenState extends ConsumerState<AdminApprovalsScreen> {
  String _search = '';

  late final _signups = PagedListController<PendingSignup>((skip, limit) {
    final repo = ref.read(companyAdminRepositoryProvider);
    Future<PageResult<PendingSignup>> page(int skip, int limit) =>
        repo.approvals(skip: skip, limit: limit);
    if (_search.isEmpty) return page(skip, limit);
    final needle = _search.toLowerCase();
    return everyMatch(
      page,
      (signup) =>
          signup.name.toLowerCase().contains(needle) ||
          signup.email.toLowerCase().contains(needle),
    );
  });

  @override
  void dispose() {
    _signups.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      initialIndex: _approvalTabIndex(widget.tab),
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.t('Approvals')),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: context.t('Signups')),
              Tab(text: context.t('Transfers')),
              Tab(text: context.t('Quotes')),
              Tab(text: context.t('Deals')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: SearchField(
                    hint: 'Search name or email',
                    onChanged: (value) {
                      _search = value;
                      _signups.reload();
                    },
                  ),
                ),
                Expanded(
                  child: PagedListView<PendingSignup>(
                    controller: _signups,
                    emptyTitle: 'No pending signups',
                    emptyIcon: Icons.how_to_reg_outlined,
                    itemBuilder: _signup,
                  ),
                ),
              ],
            ),
            _transfers(),
            const SalesApprovalList(deals: false),
            const SalesApprovalList(deals: true),
          ],
        ),
      ),
    );
  }

  Widget _decisions(
    BuildContext context, {
    required Future<void> Function(WriteRunner run) approve,
    required Future<void> Function(WriteRunner run) reject,
  }) => WriteBuilder(
    builder: (context, run) => Wrap(
      spacing: 8,
      children: [
        FilledButton(
          onPressed: run == null ? null : () => approve(run),
          child: Text(context.t('Approve')),
        ),
        OutlinedButton(
          onPressed: run == null ? null : () => reject(run),
          child: Text(context.t('Reject')),
        ),
      ],
    ),
  );

  Widget _signup(BuildContext context, PendingSignup signup) {
    final repo = ref.read(companyAdminRepositoryProvider);
    final who = {'name': signup.name, 'email': signup.email};
    return AdminCard(
      key: ValueKey(signup.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            signup.name,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Muted(signup.email),
          Muted(
            '${context.t(roleLabel(signup.role))} · ${formatDate(signup.requestedAt)}',
          ),
          const SizedBox(height: 8),
          _decisions(
            context,
            approve: (run) => _approve(context, run, signup),
            reject: (run) async {
              final reason = await askWithNote(
                context,
                title: context.t('Reject signup?'),
                message: context.t(
                  'Reject {name} ({email})? The pending account is deleted.',
                  who,
                ),
                confirm: context.t('Reject'),
                hint: context.t('Reason (optional)'),
                destructive: true,
              );
              if (reason == null || !context.mounted) return;
              await run(
                () => repo.rejectSignup(signup.id, reason: reason),
                success: 'Rejected',
                onSuccess: _signups.refresh,
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _approve(
    BuildContext context,
    WriteRunner run,
    PendingSignup signup,
  ) async {
    final choice = await showDialog<({String role, int? teamId})>(
      context: context,
      builder: (_) => _ApproveDialog(signup: signup),
    );
    if (choice == null || !context.mounted) return;
    final repo = ref.read(companyAdminRepositoryProvider);
    final changed = choice.role != signup.role || choice.teamId != null;
    final approvedOnly = context.t(
      'Approved, but the role or team could not be saved:',
    );
    await run(
      () async {
        await repo.approveSignup(signup.id);
        if (!changed) return;
        try {
          await repo.updateUser(
            signup.id,
            role: choice.role,
            teamId: choice.teamId,
          );
        } catch (error) {
          _signups.refresh();
          throw ApiException(message: '$approvedOnly ${errorMessage(error)}');
        }
      },
      success: 'Approved',
      onSuccess: _signups.refresh,
    );
  }

  Widget _transfers() => AsyncView<List<TransferRequest>>(
    value: ref.watch(companyAdminTransfersProvider),
    onRetry: () => ref.invalidate(companyAdminTransfersProvider),
    isEmpty: (requests) => requests.isEmpty,
    emptyTitle: 'No pending transfers',
    data: (requests) => RefreshIndicator(
      onRefresh: () => ref.refresh(companyAdminTransfersProvider.future),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [for (final request in requests) _transfer(request)],
      ),
    ),
  );

  Widget _transfer(TransferRequest request) => Builder(
    key: ValueKey(request.id),
    builder: (context) {
      Future<void> decide(WriteRunner run, {required bool approve}) async {
        final comment = await askWithNote(
          context,
          title: context.t(approve ? 'Approve transfer?' : 'Reject transfer?'),
          message: context.t('Move {name} from {from} to {to}.', {
            'name': request.userName,
            'from': request.currentTeam ?? context.t('No team'),
            'to': request.targetTeam,
          }),
          confirm: context.t(approve ? 'Approve' : 'Reject'),
          hint: context.t('Comment (optional)'),
          destructive: !approve,
        );
        if (comment == null || !context.mounted) return;
        await run(
          () => ref
              .read(companyAdminRepositoryProvider)
              .decideTransfer(request.id, approve: approve, comment: comment),
          success: approve ? 'Approved' : 'Rejected',
          onSuccess: () => ref.invalidate(companyAdminTransfersProvider),
        );
      }

      return AdminCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              request.userName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              '${request.currentTeam ?? context.t('No team')} → ${request.targetTeam}',
            ),
            if (request.requestedBy != null)
              Muted(
                context.t('Requested by {name} on {date}', {
                  'name': request.requestedBy,
                  'date': formatDate(request.createdAt),
                }),
              ),
            if (request.reason?.isNotEmpty ?? false) Muted(request.reason!),
            const SizedBox(height: 8),
            _decisions(
              context,
              approve: (run) => decide(run, approve: true),
              reject: (run) => decide(run, approve: false),
            ),
          ],
        ),
      );
    },
  );
}

/// The role and team to approve a signup with.
class _ApproveDialog extends ConsumerStatefulWidget {
  const _ApproveDialog({required this.signup});

  final PendingSignup signup;

  @override
  ConsumerState<_ApproveDialog> createState() => _ApproveDialogState();
}

class _ApproveDialogState extends ConsumerState<_ApproveDialog> {
  late String _role = widget.signup.role;
  int? _teamId;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.t('Approve signup?')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.t('{name} ({email}) can sign in as {role}.', {
            'name': widget.signup.name,
            'email': widget.signup.email,
            'role': context.t(roleLabel(_role)),
          }),
        ),
        const SizedBox(height: 12),
        Picker<String>(
          label: 'Role',
          value: _role,
          options: {
            for (final role in {
              'sales',
              'manager',
              'md',
              'purchase',
              'admin',
              widget.signup.role,
            })
              role: roleLabel(role),
          },
          onChanged: (value) => setState(() => _role = value),
        ),
        const SizedBox(height: 12),
        ref
            .watch(companyAdminTeamListProvider)
            .when(
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => TextButton(
                onPressed: () => ref.invalidate(companyAdminTeamListProvider),
                child: Text(context.t('Could not load teams. Tap to retry.')),
              ),
              data: (teams) => Picker<int?>(
                label: 'Team',
                value: _teamId,
                translate: false,
                options: {
                  null: context.t('No team'),
                  for (final team in teams) team.id: team.name,
                },
                onChanged: (value) => setState(() => _teamId = value),
              ),
            ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Cancel')),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, (role: _role, teamId: _teamId)),
        child: Text(context.t('Approve')),
      ),
    ],
  );
}
