import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/invoice_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/share_link_controls.dart';
import 'package:perioxia_crm/features/invoices/share.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// PDF, client share link and payment link, the same for both invoice screens.
class InvoiceLinks extends ConsumerStatefulWidget {
  const InvoiceLinks({
    super.key,
    required this.invoice,
    required this.reloading,
    required this.onChanged,
  });

  final InvoiceDoc invoice;

  /// The record is being fetched again, so writes wait for it.
  final bool reloading;
  final VoidCallback onChanged;

  @override
  ConsumerState<InvoiceLinks> createState() => _InvoiceLinksState();
}

class _InvoiceLinksState extends ConsumerState<InvoiceLinks> {
  String? _paymentUrl;

  InvoiceDoc get _invoice => widget.invoice;

  Map<String, Object?> get _args => {
    'number': _invoice.label,
    'amount': formatInr(_invoice.total),
    'client': _invoice.clientName ?? '—',
  };

  Future<void> _sharePdf(BuildContext context) async {
    final bytes = await ref.read(invoiceRepositoryProvider).pdf(_invoice.id);
    if (!context.mounted) return;
    final name = _invoice.label.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    await ref
        .read(sharerProvider)
        .pdf(bytes, '$name.pdf', shareOrigin(context));
  }

  Future<void> _createPaymentLink(BuildContext context, WriteRunner run) async {
    final confirmed = await confirmAction(
      context,
      title: 'Create payment link?',
      message: context.t(
        'Payment link for invoice {number}, {amount}, {client}.',
        _args,
      ),
      action: 'Create link',
    );
    if (!confirmed) return;
    await run(() async {
      final url = await ref
          .read(invoiceRepositoryProvider)
          .paymentLink(_invoice.id);
      if (mounted) setState(() => _paymentUrl = publicUrl(url));
    });
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(invoiceRepositoryProvider);
    return ShareLinkControls(
      shareActive: _invoice.shareActive,
      reloading: widget.reloading,
      onChanged: widget.onChanged,
      create: () => repository.createShareLink(_invoice.id),
      revoke: () => repository.revokeShareLink(_invoice.id),
      replaceMessage: context.t(
        'The current link for invoice {number} will stop working.',
        _args,
      ),
      revokeMessage: context.t(
        'The client will no longer be able to open invoice {number}.',
        _args,
      ),
      extra: (context, run) => [
        OutlinedButton.icon(
          onPressed: run == null ? null : () => run(() => _sharePdf(context)),
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: Text(context.t('Share PDF')),
        ),
        if (_invoice.isPayable && _invoice.onlinePayment != null)
          OutlinedButton.icon(
            onPressed: run == null || widget.reloading
                ? null
                : () => _createPaymentLink(context, run),
            icon: const Icon(Icons.currency_rupee, size: 18),
            label: Text(
              context.t(
                _invoice.onlinePayment == 'test'
                    ? 'Payment link (test)'
                    : 'Payment link',
              ),
            ),
          ),
      ],
      footer: [if (_paymentUrl != null) LinkRow('Payment link', _paymentUrl!)],
    );
  }
}
