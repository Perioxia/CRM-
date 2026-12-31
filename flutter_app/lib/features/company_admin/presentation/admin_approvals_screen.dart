import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/company_admin/providers/company_admin_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class AdminApprovalsScreen extends ConsumerStatefulWidget {
  const AdminApprovalsScreen({super.key});

  @override
  ConsumerState<AdminApprovalsScreen> createState() =>
      _AdminApprovalsScreenState();
}

class _AdminApprovalsScreenState extends ConsumerState<AdminApprovalsScreen> {
  late final _signups = PagedListController<PendingSignup>(
    (skip, limit) => ref
        .read(companyAdminRepositoryProvider)
        .approvals(skip: skip, limit: limit),
  );

  @override
  void dispose() {
    _signups.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.t('Approvals')),
          bottom: TabBar(
            tabs: [
              Tab(text: context.t('Signups')),
              Tab(text: context.t('Transfers')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            PagedListView<PendingSignup>(
              controller: _signups,
              emptyTitle: 'No pending signups',
              emptyIcon: Icons.how_to_reg_outlined,
              itemBuilder: _signup,
            ),
            _transfers(),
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
            approve: (run) async {
              final ok = await confirmAction(
                context,
                title: context.t('Approve signup?'),
                message: context.t('{name} ({email}) can sign in as {role}.', {
                  ...who,
                  'role': context.t(roleLabel(signup.role)),
                }),
                confirm: context.t('Approve'),
              );
              if (!ok || !context.mounted) return;
              await run(
                () => repo.approveSignup(signup.id),
                success: 'Approved',
                onSuccess: _signups.refresh,
              );
            },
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
