import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/share_link_controls.dart'
    show publicUrl;
import 'package:perioxia_crm/features/public/public_links.dart';
import 'package:perioxia_crm/features/public/public_repository.dart';
import 'package:perioxia_crm/features/public/public_scaffold.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:url_launcher/url_launcher.dart';

typedef PaymentPageOpener = Future<bool> Function(Uri url);

final paymentPageOpenerProvider = Provider<PaymentPageOpener>(
  (ref) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);

String _money(num value) => formatInr(value, decimals: 2);

/// `/p/quote/<token>` and `/p/invoice/<token>`.
class PublicDocumentScreen extends ConsumerStatefulWidget {
  const PublicDocumentScreen({
    super.key,
    required this.token,
    required this.quote,
  });

  final String token;
  final bool quote;

  @override
  ConsumerState<PublicDocumentScreen> createState() => _PublicDocumentState();
}

class _PublicDocumentState extends ConsumerState<PublicDocumentScreen> {
  late final AppLifecycleListener _lifecycle;

  /// A payment page is open outside the app, so the invoice may change.
  bool _paying = false;

  (bool, String) get _key => (widget.quote, widget.token);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (!_paying) return;
        _paying = false;
        _reload();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _reload() => ref.invalidate(publicDocumentProvider(_key));

  Future<void> _answer(
    WriteRunner run,
    PublicDocument doc, {
    required bool accept,
  }) async {
    final confirmed = await confirmAction(
      context,
      title: accept ? 'Accept quote' : 'Reject quote',
      message: context.t(
        accept
            ? 'Accept quote {number} for {total}?'
            : 'Reject quote {number} for {total}?',
        {'number': doc.number, 'total': _money(doc.total)},
      ),
      action: accept ? 'Accept quote' : 'Reject',
      destructive: !accept,
    );
    if (!confirmed || !mounted) return;
    await run(
      () => ref
          .read(publicRepositoryProvider)
          .answerQuote(widget.token, accept: accept),
      success: accept ? 'Quote accepted' : 'Quote rejected',
      onSuccess: _reload,
    );
  }

  Future<void> _pay() async {
    final url = await ref
        .read(publicRepositoryProvider)
        .paymentUrl(widget.token);
    if (!mounted) return;
    final page = customerPageLocation(url);
    if (page != null) {
      await context.push(page);
      if (mounted) _reload();
      return;
    }
    _paying = true;
    if (!await ref.read(paymentPageOpenerProvider)(Uri.parse(publicUrl(url)))) {
      _paying = false;
      throw Exception('Could not open the payment page');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = publicDocumentProvider(_key);
    final value = ref.watch(provider);
    final quote = widget.quote;
    return PublicScaffold(
      title: context.t(quote ? 'Quote' : 'Invoice'),
      child: value.when(
        loading: () => const AppLoadingIndicator(),
        error: (error, _) => isDeadLink(error)
            ? PublicMessage(
                title: quote ? 'Quote not available' : 'Invoice not available',
                message: 'This link is invalid or has been revoked.',
              )
            : PublicLoadError(error: error, onRetry: _reload),
        data: (doc) => RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: _document(context, doc),
        ),
      ),
    );
  }

  Widget _document(BuildContext context, PublicDocument doc) {
    final muted = TextStyle(fontSize: 12, color: context.desk.textSecondary);
    final taxes = switch (doc.taxMode) {
      'intra' => [('CGST', doc.cgst), ('SGST', doc.sgst)],
      'inter' => [('IGST', doc.igst)],
      _ => [('Tax', doc.tax)],
    };
    Widget amount(String label, num value, {bool strong = false}) {
      final style = strong
          ? const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)
          : null;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(child: Text(context.t(label), style: style)),
            Text(_money(value), style: style),
          ],
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        if (doc.companyName != null) Text(doc.companyName!, style: muted),
        Row(
          children: [
            Expanded(
              child: Text(
                doc.number,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Chip(label: Text(context.t(doc.status))),
          ],
        ),
        if ((doc.title ?? '').isNotEmpty) Text(doc.title!),
        if (doc.clientName != null) Text(doc.clientName!),
        if (doc.issuedDate != null)
          Text(
            '${context.t('Issued')} ${formatDate(doc.issuedDate)}',
            style: muted,
          ),
        if (doc.dueDate != null)
          Text('${context.t('Due')} ${formatDate(doc.dueDate)}', style: muted),
        const Divider(height: 32),
        for (final line in doc.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.description),
                      Text(
                        [
                          '${line.quantity} × ${_money(line.unitPrice)}',
                          if ((line.hsn ?? '').isNotEmpty) 'HSN ${line.hsn}',
                        ].join(' · '),
                        style: muted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _money(line.total),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        const Divider(height: 24),
        amount('Subtotal', doc.subtotal),
        if (doc.discount != 0) amount('Discount', doc.discount),
        for (final (label, value) in taxes) amount(label, value),
        amount('Total', doc.total, strong: true),
        if ((doc.sellerGstin ?? '').isNotEmpty ||
            (doc.buyerGstin ?? '').isNotEmpty ||
            (doc.placeOfSupply ?? '').isNotEmpty) ...[
          const Divider(height: 24),
          if ((doc.sellerGstin ?? '').isNotEmpty)
            Text(
              '${context.t('Seller GSTIN')}: ${doc.sellerGstin}',
              style: muted,
            ),
          if ((doc.buyerGstin ?? '').isNotEmpty)
            Text(
              '${context.t('Buyer GSTIN')}: ${doc.buyerGstin}',
              style: muted,
            ),
          if ((doc.placeOfSupply ?? '').isNotEmpty)
            Text(
              '${context.t('Place of supply')}: ${doc.placeOfSupply}',
              style: muted,
            ),
        ],
        if ((doc.notes ?? '').isNotEmpty) ...[
          const Divider(height: 24),
          Text(doc.notes!),
        ],
        if (doc.canAccept || doc.canReject) ...[
          const SizedBox(height: 20),
          WriteBuilder(
            builder: (context, run) => Row(
              children: [
                if (doc.canAccept)
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 48),
                      ),
                      onPressed: run == null
                          ? null
                          : () => _answer(run, doc, accept: true),
                      child: Text(context.t('Accept quote')),
                    ),
                  ),
                if (doc.canAccept && doc.canReject) const SizedBox(width: 12),
                if (doc.canReject)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(64, 48),
                      ),
                      onPressed: run == null
                          ? null
                          : () => _answer(run, doc, accept: false),
                      child: Text(context.t('Reject')),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (doc.payable) ...[
          const SizedBox(height: 20),
          WriteButton(
            label: doc.testPayment ? 'Pay now (test)' : 'Pay now',
            write: _pay,
          ),
          if (doc.testPayment)
            Text(
              context.t('Test payment: no money is taken.'),
              textAlign: TextAlign.center,
              style: muted,
            ),
        ],
      ],
    );
  }
}

/// `/p/pay/<token>`: the test payment shown while no payment provider is set
/// up.
class TestPaymentScreen extends ConsumerStatefulWidget {
  const TestPaymentScreen({super.key, required this.token});

  final String token;

  @override
  ConsumerState<TestPaymentScreen> createState() => _TestPaymentState();
}

class _TestPaymentState extends ConsumerState<TestPaymentScreen> {
  bool _done = false;

  Future<void> _complete(WriteRunner run) async {
    final confirmed = await confirmAction(
      context,
      title: 'Complete test payment',
      message: context.t(
        'This marks the invoice behind this link as paid in the CRM.',
      ),
      action: 'Complete test payment',
    );
    if (!confirmed || !mounted) return;
    await run(
      () =>
          ref.read(publicRepositoryProvider).completeTestPayment(widget.token),
      onSuccess: () => setState(() => _done = true),
    );
  }

  @override
  Widget build(BuildContext context) => PublicScaffold(
    title: context.t('Test payment'),
    child: _done
        ? const PublicMessage(
            message: 'Payment recorded. You can close this page.',
          )
        : ref
              .watch(testPaymentProvider(widget.token))
              .when(
                loading: () => const AppLoadingIndicator(),
                error: (error, _) => PublicMessage(
                  title: 'Payment not available',
                  message: errorMessage(error),
                ),
                data: (_) => _button(context),
              ),
  );

  Widget _button(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text(
        context.t(
          'Razorpay is not configured. Confirm to mark this invoice paid in the CRM (local stub).',
        ),
        textAlign: TextAlign.center,
        style: TextStyle(color: context.desk.textSecondary),
      ),
      const SizedBox(height: 20),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: run == null ? null : () => _complete(run),
          child: Text(context.t('Complete test payment')),
        ),
      ),
    ],
  );
}
