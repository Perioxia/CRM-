import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/quote.dart';
import 'package:perioxia_crm/data/repositories/quote_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/providers/deals_providers.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/features/invoices/presentation/share_link_controls.dart';
import 'package:perioxia_crm/features/quotes/presentation/quote_tile.dart';
import 'package:perioxia_crm/features/quotes/providers/pdf_share.dart';
import 'package:perioxia_crm/features/quotes/providers/quotes_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class QuoteDetailScreen extends ConsumerWidget {
  const QuoteDetailScreen({super.key, required this.quoteId});

  final int quoteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = quoteProvider(quoteId);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Quotation'))),
      body: AsyncView<Quote>(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (quote) => RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _Header(quote),
              _Actions(quote),
              _ShareLink(quote),
              _Lines(quote),
              _Totals(quote),
              _Details(quote),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header(this.quote);

  final Quote quote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref
        .watch(clientRefProvider(quote.clientId))
        .when(
          data: (client) => client.name,
          loading: () => '…',
          error: (_, _) => context.t('Client #{id}', {'id': quote.clientId}),
        );
    return Section(
      children: [
        Text(quote.heading, style: Theme.of(context).textTheme.titleLarge),
        Text(
          '${quote.number} · ${formatDate(quote.createdAt)}',
          style: TextStyle(color: context.desk.textSecondary),
        ),
        BigAmount(quoteTotal(context, quote)),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            QuoteStatusTag(quote.status),
            if (quote.approvalStatus != null) ApprovalTag(quote.approvalStatus),
          ],
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(client),
          subtitle: Text(context.t('Client')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/clients/${quote.clientId}'),
        ),
        if (quote.dealId != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('Deal #{id}', {'id': quote.dealId})),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/deals/${quote.dealId}'),
          ),
      ],
    );
  }
}

typedef _Action = ({
  String label,
  String title,
  String message,
  String success,
  Future<void> Function() write,
});

class _Actions extends ConsumerWidget {
  const _Actions(this.quote);

  final Quote quote;

  Future<void> _confirmAndRun(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    _Action action,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: action.title,
      message: action.message,
      action: action.label,
      args: {'number': quote.number, 'amount': formatInr(quote.total)},
    );
    if (!confirmed || !context.mounted) return;
    final revision = ref.read(pipelineRevisionProvider.notifier);
    await run(() async {
      await action.write();
      revision.bump();
    }, success: action.success);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = appRoleOf(ref.watch(authProvider).user);
    final approver = role == AppRole.md || role == AppRole.admin;
    final repository = ref.watch(quoteRepositoryProvider);
    final pending = quote.isDraft && quote.approvalPending;
    final orderId = quote.salesOrderId;

    final actions = <_Action>[
      if (pending && approver) ...[
        (
          label: 'Approve discount',
          title: 'Approve discount?',
          message: 'Approve the discount on {number} ({amount})?',
          success: 'Quote approved',
          write: () => repository.approve(quote.id),
        ),
        (
          label: 'Reject discount',
          title: 'Reject discount?',
          message: '{number} cannot be accepted after this.',
          success: 'Discount rejected',
          write: () => repository.reject(quote.id),
        ),
      ],
      if (quote.isDraft && !quote.approvalPending) ...[
        if (!quote.approvalRejected)
          (
            label: 'Accept',
            title: 'Accept quote?',
            message:
                'Accept {number} for {amount}? This creates a sales order.',
            success: 'Quote accepted. Sales order created.',
            write: () => repository.accept(quote.id),
          ),
        (
          label: 'Reject',
          title: 'Reject quote?',
          message: 'Reject {number}? This cannot be undone.',
          success: 'Quote rejected',
          write: () => repository.reject(quote.id),
        ),
      ],
      if (quote.status == 'accepted' &&
          orderId != null &&
          quote.invoiceId == null)
        (
          label: 'Create invoice',
          title: 'Create invoice?',
          message: 'Create an invoice for {number} ({amount})? It goes to Purchase for approval.',
          success: 'Invoice created and sent to Purchase for approval',
          write: () => repository.invoiceSalesOrder(orderId),
        ),
    ];

    return Section(
      children: [
        if (pending && !approver)
          Text(
            context.t(
              'Waiting for admin or MD approval of the discount. It cannot be accepted until then.',
            ),
            style: TextStyle(color: context.desk.warning),
          ),
        if (quote.isDraft && quote.approvalRejected)
          Text(
            context.t(
              'The discount was rejected, so this quote cannot be accepted.',
            ),
            style: TextStyle(color: context.desk.error),
          ),
        if (orderId != null) InfoRow('Sales order', '#$orderId'),
        if (quote.invoiceId != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.t('Invoice #{id}', {'id': quote.invoiceId})),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/invoices/${quote.invoiceId}'),
          ),
        if (quote.paymentUrl != null) ...[
          Text(context.t('Payment link')),
          SelectableText(quote.paymentUrl!),
        ],
        const SizedBox(height: 8),
        WriteBuilder(
          builder: (context, run) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final action in actions)
                FilledButton(
                  onPressed: run == null
                      ? null
                      : () => _confirmAndRun(context, ref, run, action),
                  child: Text(context.t(action.label)),
                ),
              Builder(
                builder: (context) => OutlinedButton.icon(
                  onPressed: run == null
                      ? null
                      : () => run(() => shareQuotePdf(ref, context, quote)),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: Text(context.t('Share PDF')),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The client portal link, as on the web deal page.
class _ShareLink extends ConsumerWidget {
  const _ShareLink(this.quote);

  final Quote quote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(quoteRepositoryProvider);
    return ShareLinkControls(
      shareActive: quote.shareActive,
      reloading: ref.watch(quoteProvider(quote.id)).isLoading,
      onChanged: () => ref.invalidate(quoteProvider(quote.id)),
      create: () => repository.createShareLink(quote.id),
      revoke: () => repository.revokeShareLink(quote.id),
      replaceMessage: context.t(
        'The current link for quote {number} will stop working.',
        {'number': quote.number},
      ),
      revokeMessage: context.t(
        'The client will no longer be able to open quote {number}.',
        {'number': quote.number},
      ),
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines(this.quote);

  final Quote quote;

  @override
  Widget build(BuildContext context) => Section(
    title: 'Items',
    children: [
      if (quote.lines.isEmpty) Text(context.t('No items')),
      for (final line in quote.lines) ...[
        Text(
          line.description,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        InfoRow(
          'Quantity × price',
          '${line.quantity} × ${formatInr(line.unitPrice)}',
        ),
        InfoRow('Amount', formatInr(line.total)),
        InfoRow(
          'Tax',
          line.taxRate == null
              ? formatInr(line.tax)
              : '${formatInr(line.tax)} (${line.taxRate}%)',
        ),
        if (line.hsn != null) InfoRow('HSN/SAC', line.hsn!),
        const Divider(),
      ],
    ],
  );
}

/// The server's figures; nothing here is worked out on the phone.
class _Totals extends StatelessWidget {
  const _Totals(this.quote);

  final Quote quote;

  @override
  Widget build(BuildContext context) => Section(
    title: 'Totals',
    children: [
      InfoRow('Subtotal', formatInr(quote.subtotal)),
      if (quote.taxMode == 'intra') ...[
        InfoRow('CGST', formatInr(quote.cgst)),
        InfoRow('SGST', formatInr(quote.sgst)),
      ] else if (quote.taxMode == 'inter')
        InfoRow('IGST', formatInr(quote.igst)),
      InfoRow('Tax', formatInr(quote.tax)),
      const Divider(),
      InfoRow('Total', quoteTotal(context, quote), bold: true),
    ],
  );
}

class _Details extends StatelessWidget {
  const _Details(this.quote);

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final texts = {
      'Executive summary': quote.executiveSummary,
      'Scope': quote.scopeText,
      'Notes': quote.notes,
    };
    return Section(
      title: 'Details',
      children: [
        InfoRow('Billing', context.t(quote.isMonthly ? 'Monthly' : 'One time')),
        if (quote.validityDays != null)
          InfoRow(
            'Valid for',
            context.t('{count} days', {'count': quote.validityDays}),
          ),
        if (quote.project != null) InfoRow('Project', quote.project!),
        if (quote.website != null) InfoRow('Website', quote.website!),
        if (quote.sellerGstin != null)
          InfoRow('Seller GSTIN', quote.sellerGstin!),
        if (quote.buyerGstin != null) InfoRow('Buyer GSTIN', quote.buyerGstin!),
        if (quote.placeOfSupply != null)
          InfoRow('Place of supply', quote.placeOfSupply!),
        for (final text in texts.entries)
          if (text.value != null) ...[
            const SizedBox(height: 8),
            Text(
              context.t(text.key),
              style: TextStyle(color: context.desk.textSecondary),
            ),
            Text(text.value!),
          ],
      ],
    );
  }
}
