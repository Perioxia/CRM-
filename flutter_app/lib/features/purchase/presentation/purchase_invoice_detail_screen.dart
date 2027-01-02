import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/purchase_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/invoice_actions.dart';
import 'package:perioxia_crm/features/orders/presentation/invoice_detail_screen.dart';
import 'package:perioxia_crm/features/purchase/providers/purchase_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const _paymentMethods = [
  ('bank_transfer', 'Bank Transfer'),
  ('upi', 'UPI'),
  ('cash', 'Cash'),
  ('cheque', 'Cheque'),
];

class PurchaseInvoiceDetailScreen extends ConsumerWidget {
  const PurchaseInvoiceDetailScreen({super.key, required this.invoiceId});

  final int invoiceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = purchaseInvoiceDetailProvider(invoiceId);
    final invoice = ref.watch(provider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Invoice'))),
      body: AsyncView<InvoiceDoc>(
        value: invoice,
        onRetry: () => ref.invalidate(provider),
        data: (doc) => RefreshIndicator(
          onRefresh: () => settleRefresh(ref.refresh(provider.future)),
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
              _Actions(invoice: doc, reloading: invoice.isLoading),
              InvoiceLinks(
                invoice: doc,
                reloading: invoice.isLoading,
                onChanged: () => ref.invalidate(provider),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Send, mark paid and remind. Which of them shows follows the web page.
class _Actions extends ConsumerWidget {
  const _Actions({required this.invoice, required this.reloading});

  final InvoiceDoc invoice;
  final bool reloading;

  Map<String, Object?> _args(BuildContext context) => {
    'number': invoice.label,
    'amount': formatInr(invoice.total),
    'client': invoice.clientName ?? context.t('Unknown client'),
  };

  /// Runs a purchase write and shows the server's own message.
  Future<void> _write(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    Future<String> Function() write,
  ) {
    final messenger = ScaffoldMessenger.of(context);
    var message = '';
    return run(
      () async {
        try {
          message = await write();
        } finally {
          // Reloads even after a failure: the server may have acted anyway.
          if (context.mounted) {
            ref.invalidate(purchaseInvoiceDetailProvider(invoice.id));
            ref.invalidate(purchaseDashboardProvider);
          }
        }
      },
      onSuccess: () => messenger.showSnackBar(SnackBar(content: Text(message))),
    );
  }

  Future<void> _send(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Send invoice?',
      message: context.t(
        invoice.status == 'Draft'
            ? '{number}, {amount}, {client}. It is emailed to the client and '
                  'moves to Pending.'
            : '{number}, {amount}, {client}. It is emailed to the client.',
        _args(context),
      ),
      action: 'Send',
    );
    if (!confirmed || !context.mounted) return;
    await _write(
      context,
      ref,
      run,
      () => ref.read(purchaseRepositoryProvider).sendInvoice(invoice.id),
    );
  }

  Future<void> _remind(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Send payment reminder?',
      message: context.t(
        'Reminder for invoice {number}, {amount}, {client}.',
        _args(context),
      ),
      action: 'Send reminder',
    );
    if (!confirmed || !context.mounted) return;
    await _write(
      context,
      ref,
      run,
      () => ref.read(purchaseRepositoryProvider).sendReminder(invoice.id),
    );
  }

  Future<void> _markPaid(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final payment = await showDialog<_Payment>(
      context: context,
      builder: (_) => _PaymentDialog(amount: formatInr(invoice.total)),
    );
    if (payment == null || !context.mounted) return;
    final method = _paymentMethods.firstWhere((m) => m.$1 == payment.method).$2;
    final confirmed = await confirmAction(
      context,
      title: 'Mark as paid?',
      message: context.t(
        '{number}, {amount}, {client}. Paid on {date} by {method}. It is '
        'recorded in Payments Received.',
        {
          ..._args(context),
          'date': formatDate(payment.date),
          'method': context.t(method),
        },
      ),
      action: 'Mark paid',
    );
    if (!confirmed || !context.mounted) return;
    await _write(
      context,
      ref,
      run,
      () => ref
          .read(purchaseRepositoryProvider)
          .markPaid(
            invoice.id,
            paymentDate: formatApiDate(payment.date),
            paymentMethod: payment.method,
            reference: payment.reference,
          ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = invoice.status == 'Draft';
    final open = invoice.status == 'Pending' || invoice.status == 'Overdue';
    if (!draft && !open) return const SizedBox.shrink();
    return WriteBuilder(
      builder: (context, run) {
        final enabled = run != null && !reloading;
        return SectionCard(
          title: 'Actions',
          children: [
            if (!enabled) const LinearProgressIndicator(),
            if (draft)
              FilledButton.icon(
                onPressed: enabled ? () => _send(context, ref, run) : null,
                icon: const Icon(Icons.send_outlined, size: 20),
                label: Text(context.t('Send to client')),
              ),
            if (open) ...[
              FilledButton.icon(
                onPressed: enabled ? () => _markPaid(context, ref, run) : null,
                icon: const Icon(Icons.paid_outlined, size: 20),
                label: Text(context.t('Mark paid')),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: enabled ? () => _send(context, ref, run) : null,
                icon: const Icon(Icons.send_outlined, size: 20),
                label: Text(context.t('Send to client')),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: enabled ? () => _remind(context, ref, run) : null,
                icon: const Icon(Icons.notifications_active_outlined, size: 20),
                label: Text(context.t('Send reminder')),
              ),
            ],
          ],
        );
      },
    );
  }
}

typedef _Payment = ({DateTime date, String method, String reference});

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.amount});

  final String amount;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  DateTime _date = DateTime.now();
  String _method = 'bank_transfer';
  final _reference = TextEditingController();

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(context.t('Record Payment')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow('Amount', widget.amount, strong: true),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(formatDate(_date)),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _method,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.t('Payment Method')),
            items: [
              for (final (value, label) in _paymentMethods)
                DropdownMenuItem(value: value, child: Text(context.t(label))),
            ],
            onChanged: (value) => _method = value!,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reference,
            decoration: InputDecoration(
              labelText: context.t('Reference / UTR Number'),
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
          onPressed: () => Navigator.pop(context, (
            date: _date,
            method: _method,
            reference: _reference.text.trim(),
          )),
          child: Text(context.t('Continue')),
        ),
      ],
    );
  }
}
