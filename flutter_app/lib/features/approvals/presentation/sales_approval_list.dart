import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/sales_approval.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/data/repositories/quote_repository.dart';
import 'package:perioxia_crm/features/approvals/providers/sales_approval_providers.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/features/quotes/providers/pdf_share.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Quotes or deals waiting for an MD or admin decision.
class SalesApprovalList extends ConsumerWidget {
  const SalesApprovalList({super.key, required this.deals});

  final bool deals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView<PendingApprovals>(
      value: ref.watch(pendingApprovalsProvider),
      onRetry: () => ref.invalidate(pendingApprovalsProvider),
      isEmpty: (pending) => (deals ? pending.deals : pending.quotes).isEmpty,
      emptyTitle: deals
          ? 'No deals waiting for approval.'
          : 'No quotes waiting for approval.',
      emptyIcon: Icons.verified_outlined,
      data: (pending) {
        final items = deals ? pending.deals : pending.quotes;
        return RefreshIndicator(
          onRefresh: () => ref.refresh(pendingApprovalsProvider.future),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, index) => _ApprovalCard(
              items[index],
              deal: deals,
              key: ValueKey(items[index].id),
            ),
          ),
        );
      },
    );
  }
}

class _ApprovalCard extends ConsumerWidget {
  const _ApprovalCard(this.item, {super.key, required this.deal});

  final SalesApproval item;
  final bool deal;

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run, {
    required bool approve,
  }) async {
    final amount = formatInr(item.amount);
    final confirmed = await confirmAction(
      context,
      title: switch ((deal, approve)) {
        (true, true) => 'Approve deal?',
        (true, false) => 'Reject deal?',
        (false, true) => 'Approve discount?',
        (false, false) => 'Reject discount?',
      },
      message: switch ((deal, approve)) {
        (true, true) => '{title} for {amount} can then be closed.',
        (true, false) =>
          '{title} for {amount} cannot be closed while rejected.',
        (false, true) => 'Approve the discount on {number} ({amount})?',
        (false, false) => '{number} cannot be accepted after this.',
      },
      action: approve ? 'Approve' : 'Reject',
      args: {'title': item.title, 'number': item.title, 'amount': amount},
    );
    if (!confirmed || !context.mounted) return;
    final quotes = ref.read(quoteRepositoryProvider);
    final deals = ref.read(dealRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    final write = deal
        ? (approve ? deals.approve : deals.reject)
        : (approve ? quotes.approve : quotes.reject);
    await run(
      () async {
        await write(item.id);
        revision.bump();
      },
      success: switch ((deal, approve)) {
        (true, true) => 'Deal approved',
        (true, false) => 'Deal rejected',
        (false, true) => 'Quote approved',
        (false, false) => 'Discount rejected',
      },
    );
  }

  Future<void> _sharePdf(BuildContext context, WidgetRef ref) async {
    final quote = await ref.read(quoteRepositoryProvider).get(item.id);
    if (context.mounted) await shareQuotePdf(ref, context, quote);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // An admin may approve but may not open the deal or quote screens.
    final role = appRoleOf(ref.watch(authProvider).user);
    final detail = deal ? '/deals/${item.id}' : '/quotes/${item.id}';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              [
                ?item.clientName,
                ?item.project,
                formatInr(item.amount),
              ].join(' · '),
            ),
            const SizedBox(height: 8),
            WriteBuilder(
              builder: (context, run) => Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilledButton(
                    onPressed: run == null
                        ? null
                        : () => _decide(context, ref, run, approve: true),
                    child: Text(context.t('Approve')),
                  ),
                  OutlinedButton(
                    onPressed: run == null
                        ? null
                        : () => _decide(context, ref, run, approve: false),
                    child: Text(context.t('Reject')),
                  ),
                  if (!deal)
                    Builder(
                      builder: (context) => TextButton.icon(
                        onPressed: run == null
                            ? null
                            : () => run(() => _sharePdf(context, ref)),
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('PDF'),
                      ),
                    ),
                  if (canAccess(detail, role))
                    TextButton(
                      onPressed: () => context.push(detail),
                      child: Text(context.t(deal ? 'Deal' : 'Quotation')),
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
