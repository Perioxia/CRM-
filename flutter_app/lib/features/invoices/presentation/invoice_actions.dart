import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/invoice_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/share.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Public pages live on the web host, which is also the API host.
String publicUrl(String path) =>
    Uri.parse(AppConstants.apiBaseUrl).resolve(path).toString();

Rect? _origin(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
}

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
  String? _shareUrl;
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
    await ref.read(sharerProvider).pdf(bytes, '$name.pdf', _origin(context));
  }

  Future<void> _createShareLink(BuildContext context, WriteRunner run) async {
    if (_invoice.shareActive &&
        !await confirmAction(
          context,
          title: 'New share link?',
          message: context.t(
            'The current link for invoice {number} will stop working.',
            _args,
          ),
          action: 'Create new link',
        )) {
      return;
    }
    await run(
      () async {
        final path = await ref
            .read(invoiceRepositoryProvider)
            .createShareLink(_invoice.id);
        if (mounted) setState(() => _shareUrl = publicUrl(path));
      },
      success: 'Share link ready',
      onSuccess: widget.onChanged,
    );
  }

  Future<void> _revoke(BuildContext context, WriteRunner run) async {
    final confirmed = await confirmAction(
      context,
      title: 'Revoke share link?',
      message: context.t(
        'The client will no longer be able to open invoice {number}.',
        _args,
      ),
      action: 'Revoke',
      destructive: true,
    );
    if (!confirmed) return;
    await run(
      () async {
        await ref.read(invoiceRepositoryProvider).revokeShareLink(_invoice.id);
        if (mounted) setState(() => _shareUrl = null);
      },
      success: 'Share link revoked',
      onSuccess: widget.onChanged,
    );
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
    return WriteBuilder(
      builder: (context, run) {
        final enabled = run != null && !widget.reloading;
        return SectionCard(
          title: 'Share',
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: run == null
                      ? null
                      : () => run(() => _sharePdf(context)),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: Text(context.t('Share PDF')),
                ),
                OutlinedButton.icon(
                  onPressed: enabled
                      ? () => _createShareLink(context, run)
                      : null,
                  icon: const Icon(Icons.link, size: 18),
                  label: Text(
                    context.t(
                      _invoice.shareActive
                          ? 'Regenerate link'
                          : 'Client share link',
                    ),
                  ),
                ),
                if (_invoice.shareActive)
                  TextButton(
                    onPressed: enabled ? () => _revoke(context, run) : null,
                    child: Text(context.t('Revoke link')),
                  ),
                if (_invoice.isPayable)
                  OutlinedButton.icon(
                    onPressed: enabled
                        ? () => _createPaymentLink(context, run)
                        : null,
                    icon: const Icon(Icons.currency_rupee, size: 18),
                    label: Text(context.t('Payment link')),
                  ),
              ],
            ),
            if (run == null) const LinearProgressIndicator(),
            if (_shareUrl != null) _LinkRow('Share link', _shareUrl!),
            if (_paymentUrl != null) _LinkRow('Payment link', _paymentUrl!),
          ],
        );
      },
    );
  }
}

class _LinkRow extends ConsumerWidget {
  const _LinkRow(this.title, this.url);

  final String title;
  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.t(title)),
                SelectableText(url, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
          IconButton(
            tooltip: context.t('Copy link'),
            icon: const Icon(Icons.copy, size: 20),
            onPressed: () => runWrite(
              context,
              () => Clipboard.setData(ClipboardData(text: url)),
              success: 'Link copied',
            ),
          ),
          IconButton(
            tooltip: context.t('Share link'),
            icon: const Icon(Icons.share_outlined, size: 20),
            onPressed: () => runWrite(
              context,
              () => ref.read(sharerProvider).text(url, _origin(context)),
            ),
          ),
        ],
      ),
    );
  }
}
