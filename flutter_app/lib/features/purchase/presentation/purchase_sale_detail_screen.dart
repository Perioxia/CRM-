import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/purchase_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/purchase/presentation/purchase_sales_list_screen.dart';
import 'package:perioxia_crm/features/purchase/providers/purchase_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class PurchaseSaleDetailScreen extends ConsumerWidget {
  const PurchaseSaleDetailScreen({super.key, required this.saleId});

  final int saleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sale = ref.watch(purchaseSaleDetailProvider(saleId));
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Review invoice'))),
      body: AsyncView<SaleDetail>(
        value: sale,
        onRetry: () => ref.invalidate(purchaseSaleDetailProvider(saleId)),
        data: (data) => RefreshIndicator(
          onRefresh: () => settleRefresh(
            ref.refresh(purchaseSaleDetailProvider(saleId).future),
          ),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              SectionCard(
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    children: [
                      Text(
                        data.label,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      InvoiceStatusBadge(reviewState(data.status)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    data.clientName ?? context.t('Unknown client'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (data.clientEmail != null) Text(data.clientEmail!),
                  InfoRow('Salesperson', data.salesperson ?? '—'),
                ],
              ),
              InvoiceAmounts(
                lines: data.lines,
                subtotal: data.subtotal,
                taxRows: [('Tax', data.tax)],
                discount: data.discount,
                discountLabel: context.t('Discount ({percent}%)', {
                  'percent': formatQuantity(
                    double.parse(data.discountPercent.toStringAsFixed(1)),
                  ),
                }),
                total: data.amount,
              ),
              if (data.discountPercent >= 10) const _DiscountWarning(),
              SectionCard(
                title: 'Invoice Linkage',
                children: [
                  InfoRow('Sale', 'SAL-${data.id}'),
                  InfoRow('Invoice status', context.t(data.status)),
                ],
              ),
              SectionCard(
                title: 'Audit Trail',
                children: [
                  InfoRow('Created by', data.salesperson ?? '—'),
                  if (data.status == 'Draft')
                    Text(context.t('Awaiting review')),
                ],
              ),
              if (data.status == 'Draft')
                _Review(sale: data, reloading: sale.isLoading),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscountWarning extends StatelessWidget {
  const _DiscountWarning();

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(
      leading: Icon(Icons.warning_amber_rounded, color: context.desk.warning),
      title: Text(context.t('High Discount Applied')),
      subtitle: Text(
        context.t('Discount exceeds 10% threshold. Review required.'),
      ),
    ),
  );
}

/// Approve and reject. Only a draft is waiting for either.
class _Review extends ConsumerWidget {
  const _Review({required this.sale, required this.reloading});

  final SaleDetail sale;
  final bool reloading;

  Map<String, Object?> _args(BuildContext context) => {
    'number': sale.label,
    'amount': formatInr(sale.amount),
    'client': sale.clientName ?? context.t('Unknown client'),
  };

  Future<void> _write(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    Future<void> Function() write,
    String success,
  ) => run(() async {
    try {
      await write();
    } finally {
      // Reloads even after a failure: the server may have acted anyway.
      if (context.mounted) {
        ref.invalidate(purchaseSaleDetailProvider(sale.id));
        ref.invalidate(purchaseDashboardProvider);
      }
    }
  }, success: success);

  Future<void> _approve(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Approve invoice?',
      message: context.t(
        '{number}, {amount}, {client}. It gets its final invoice number and '
        'moves to Pending.',
        _args(context),
      ),
      action: 'Approve',
    );
    if (!confirmed || !context.mounted) return;
    await _write(
      context,
      ref,
      run,
      () => ref.read(purchaseRepositoryProvider).approveSale(sale.id),
      'Approved',
    );
  }

  Future<void> _reject(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(
        message: context.t(
          '{number}, {amount}, {client}. It is cancelled and its stock is '
          'returned.',
          _args(context),
        ),
      ),
    );
    if (reason == null || !context.mounted) return;
    await _write(
      context,
      ref,
      run,
      () => ref.read(purchaseRepositoryProvider).rejectSale(sale.id, reason),
      'Rejected',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WriteBuilder(
      builder: (context, run) {
        final enabled = run != null && !reloading;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!enabled) const LinearProgressIndicator(),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: enabled ? () => _approve(context, ref, run) : null,
              child: Text(context.t('Approve')),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(64, 48),
                foregroundColor: context.desk.error,
              ),
              onPressed: enabled ? () => _reject(context, ref, run) : null,
              child: Text(context.t('Reject')),
            ),
          ],
        );
      },
    );
  }
}

/// Confirms a rejection and collects the required reason.
class _RejectDialog extends StatefulWidget {
  const _RejectDialog({required this.message});

  final String message;

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(context.t('Reject invoice?')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.message),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            autofocus: true,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: context.t('Reason')),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('Cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: context.desk.error,
            foregroundColor: context.desk.textInverse,
          ),
          onPressed: _reason.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _reason.text.trim()),
          child: Text(context.t('Reject')),
        ),
      ],
    );
  }
}
