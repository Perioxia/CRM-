import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/quote.dart';
import 'package:perioxia_crm/data/repositories/quote_repository.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';

typedef QuoteScope = ({int? dealId, int? clientId});

final quoteListProvider = FutureProvider.autoDispose
    .family<List<Quote>, QuoteScope>((ref, scope) {
      ref.refreshOnPipelineWrite();
      return ref
          .watch(quoteRepositoryProvider)
          .list(dealId: scope.dealId, clientId: scope.clientId);
    });

final quoteProvider = FutureProvider.autoDispose.family<Quote, int>((ref, id) {
  ref.refreshOnPipelineWrite();
  return ref.watch(quoteRepositoryProvider).get(id);
});

final quotePlansProvider = FutureProvider.autoDispose<List<QuotePlan>>(
  (ref) => ref.watch(quoteRepositoryProvider).plans(),
);
