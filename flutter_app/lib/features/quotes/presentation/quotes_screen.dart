import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/quote.dart';
import 'package:perioxia_crm/features/quotes/presentation/quote_tile.dart';
import 'package:perioxia_crm/features/quotes/providers/pdf_share.dart';
import 'package:perioxia_crm/features/quotes/providers/quotes_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// The path of the create wizard for the same deal or client.
String newQuotePath(QuoteScope scope) => Uri(
  path: '/quotes/new',
  queryParameters: {
    if (scope.clientId != null) 'client_id': '${scope.clientId}',
    if (scope.dealId != null) 'deal_id': '${scope.dealId}',
  },
).toString();

class QuotesScreen extends ConsumerWidget {
  const QuotesScreen({super.key, this.dealId, this.clientId});

  final int? dealId;
  final int? clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = (dealId: dealId, clientId: clientId);
    final provider = quoteListProvider(scope);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Quotations'))),
      floatingActionButton: FloatingActionButton(
        tooltip: context.t('New quotation'),
        onPressed: () => context.push(newQuotePath(scope)),
        child: const Icon(Icons.add),
      ),
      body: AsyncView<List<Quote>>(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        isEmpty: (quotes) => quotes.isEmpty,
        emptyTitle: 'No quotes yet',
        emptyIcon: Icons.request_quote_outlined,
        data: (quotes) => RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
            itemCount: quotes.length,
            itemBuilder: (context, index) =>
                QuoteTile(quotes[index], actions: _TileActions(quotes[index])),
          ),
        ),
      ),
    );
  }
}

class _TileActions extends ConsumerWidget {
  const _TileActions(this.quote);

  final Quote quote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WriteBuilder(
      builder: (context, run) => Wrap(
        spacing: 8,
        children: [
          TextButton.icon(
            onPressed: run == null
                ? null
                : () => run(() => shareQuotePdf(ref, context, quote)),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('PDF'),
          ),
          if (quote.dealId != null)
            TextButton(
              onPressed: () => context.push('/deals/${quote.dealId}'),
              child: Text(context.t('Deal')),
            ),
        ],
      ),
    );
  }
}
