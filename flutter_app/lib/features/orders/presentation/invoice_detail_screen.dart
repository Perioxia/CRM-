import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/invoice_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/invoice_actions.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

final _invoiceProvider = FutureProvider.autoDispose.family<InvoiceDoc, int>(
  (ref, id) => ref.watch(invoiceRepositoryProvider).invoice(id),
);

final _accountingProvider = FutureProvider.autoDispose
    .family<AccountingState, int>(
      (ref, id) => ref.watch(invoiceRepositoryProvider).accounting(id),
    );

class InvoiceDetailScreen extends ConsumerWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});

  final int invoiceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoice = ref.watch(_invoiceProvider(invoiceId));
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Invoice'))),
      body: AsyncView<InvoiceDoc>(
        value: invoice,
        onRetry: () => ref.invalidate(_invoiceProvider(invoiceId)),
        data: (doc) => RefreshIndicator(
          onRefresh: () =>
              settleRefresh(ref.refresh(_invoiceProvider(invoiceId).future)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              InvoiceHeading(doc),
              InvoiceAmounts(
                lines: doc.lines,
                subtotal: doc.subtotal,
                taxRows: doc.taxRows,
                discount: doc.discount,
                total: doc.total,
              ),
              InvoiceFacts(doc),
              PaymentTimeline(doc),
              InvoiceLinks(
                invoice: doc,
                reloading: invoice.isLoading,
                onChanged: () => ref.invalidate(_invoiceProvider(invoiceId)),
              ),
              _Compliance(invoice: doc, reloading: invoice.isLoading),
            ],
          ),
        ),
      ),
    );
  }
}

/// Number, status and who is billed.
class InvoiceHeading extends StatelessWidget {
  const InvoiceHeading(this.invoice, {super.key});

  final InvoiceDoc invoice;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(invoice.label, style: Theme.of(context).textTheme.titleLarge),
            InvoiceStatusBadge(invoice.status),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          invoice.clientName ?? context.t('Unknown client'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        ?_optional(invoice.clientEmail),
        ?_optional(invoice.clientAddress),
      ],
    );
  }

  Widget? _optional(String? text) =>
      text == null || text.isEmpty ? null : Text(text);
}

/// Dates and GST identifiers, as the server holds them.
class InvoiceFacts extends StatelessWidget {
  const InvoiceFacts(this.invoice, {super.key});

  final InvoiceDoc invoice;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Invoice details',
      children: [
        InfoRow('Issued', formatDate(invoice.issued)),
        InfoRow('Due date', formatDate(invoice.due)),
        for (final (label, value) in [
          ('Seller GSTIN', invoice.sellerGstin),
          ('Buyer GSTIN', invoice.buyerGstin),
          ('Place of supply', invoice.placeOfSupply),
          (invoice.irnTest ? 'Test IRN (not registered)' : 'IRN', invoice.irn),
          ('Ack No', invoice.ackNo),
        ])
          if (value != null && value.isNotEmpty) InfoRow(label, value),
        if (invoice.ackDate != null)
          InfoRow('Ack date', formatDateTime(invoice.ackDate)),
        if (invoice.termDays case final days?)
          InfoRow('Payment Terms', context.t('Net {days}', {'days': days})),
      ],
    );
  }
}

/// The steps of `paymentTimeline` in `InvoiceDetailPage.jsx`, worked out from
/// the status and the two dates.
class PaymentTimeline extends StatelessWidget {
  const PaymentTimeline(this.invoice, {super.key});

  final InvoiceDoc invoice;

  @override
  Widget build(BuildContext context) {
    final paid = invoice.status == 'Paid';
    final sent = const {'Pending', 'Overdue', 'Paid'}.contains(invoice.status);
    final steps = [
      if (invoice.issued != null) ('Invoice Created', invoice.issued, true),
      if (sent) ('Invoice Sent', invoice.issued, true),
      if (invoice.due != null) ('Payment Due', invoice.due, paid),
      // The server does not send the day it was paid.
      ('Payment Received', null, paid),
    ];
    return SectionCard(
      title: 'Payment Timeline',
      children: [
        for (final (label, date, done) in steps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(
                  done ? Icons.check_circle : Icons.schedule,
                  size: 20,
                  color: done ? context.desk.success : context.desk.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(context.t(label))),
                Text(
                  date != null
                      ? formatDate(date)
                      : context.t(done ? 'Done' : 'Pending'),
                  style: TextStyle(
                    fontSize: 12,
                    color: context.desk.textSecondary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// E-invoice number and accounting sync, both of which call outside services.
class _Compliance extends ConsumerWidget {
  const _Compliance({required this.invoice, required this.reloading});

  final InvoiceDoc invoice;
  final bool reloading;

  Future<void> _generateIrn(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Generate IRN?',
      message: context.t(
        'Register invoice {number}, {amount}, with the e-invoice service.',
        {'number': invoice.label, 'amount': formatInr(invoice.total)},
      ),
      action: 'Generate IRN',
    );
    if (!confirmed) return;
    await run(() async {
      try {
        await ref.read(invoiceRepositoryProvider).createEinvoice(invoice.id);
      } finally {
        if (context.mounted) ref.invalidate(_invoiceProvider(invoice.id));
      }
    }, success: 'IRN generated');
  }

  Future<void> _sync(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Sync to accounting?',
      message: context.t('Send invoice {number}, {amount}, to accounting.', {
        'number': invoice.label,
        'amount': formatInr(invoice.total),
      }),
      action: 'Sync',
    );
    if (!confirmed) return;
    await run(() async {
      try {
        await ref.read(invoiceRepositoryProvider).syncAccounting(invoice.id);
      } finally {
        if (context.mounted) ref.invalidate(_accountingProvider(invoice.id));
      }
    }, success: 'Sent to accounting');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounting = ref.watch(_accountingProvider(invoice.id));
    final generateLabel = invoice.einvoiceMode == 'test'
        ? 'Generate test IRN'
        : 'Generate IRN';
    final canGenerate =
        invoice.einvoiceMode != null &&
        (invoice.irn == null ||
            (invoice.irnTest && invoice.einvoiceMode == 'live')) &&
        invoice.sellerGstin != null &&
        invoice.buyerGstin != null;
    return WriteBuilder(
      builder: (context, run) {
        final enabled = run != null && !reloading && !accounting.isLoading;
        return SectionCard(
          title: 'Accounting',
          children: [
            accounting.when(
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(context.t(errorMessage(error))),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(_accountingProvider(invoice.id)),
                    child: Text(context.t('Retry')),
                  ),
                ],
              ),
              data: (state) => Text(
                state.status == null
                    ? context.t('Not synced')
                    : '${state.provider ?? ''} · ${context.t(state.status!)}',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: enabled ? () => _sync(context, ref, run) : null,
                  child: Text(context.t('Sync to accounting')),
                ),
                if (canGenerate)
                  OutlinedButton(
                    onPressed: enabled
                        ? () => _generateIrn(context, ref, run)
                        : null,
                    child: Text(context.t(generateLabel)),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}
