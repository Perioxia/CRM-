import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

/// Which deals the board and list show. A null pipeline means the server's
/// default on the board and every pipeline in the list.
typedef DealFilter = ({int? pipelineId, String view});

final dealFilterProvider = NotifierProvider<DealFilterNotifier, DealFilter>(
  DealFilterNotifier.new,
);

class DealFilterNotifier extends Notifier<DealFilter> {
  @override
  DealFilter build() {
    ref.watch(dataScopeProvider);
    return (pipelineId: null, view: '');
  }

  void selectPipeline(int? id) => state = (pipelineId: id, view: state.view);

  void selectView(String view) =>
      state = (pipelineId: state.pipelineId, view: view);
}

final pipelinesProvider = FutureProvider.autoDispose<List<Pipeline>>(
  (ref) => ref.watch(dealRepositoryProvider).pipelines(),
);

final savedViewsProvider = FutureProvider.autoDispose<List<SavedView>>(
  (ref) => ref.watch(dealRepositoryProvider).savedViews(),
);

final dealStagesProvider = FutureProvider.autoDispose
    .family<List<DealStage>, int>(
      (ref, pipelineId) => ref.watch(dealRepositoryProvider).stages(pipelineId),
    );

final dealBoardProvider = FutureProvider.autoDispose<DealBoard>((ref) {
  ref.refreshOnPipelineWrite();
  final filter = ref.watch(dealFilterProvider);
  return ref
      .watch(dealRepositoryProvider)
      .board(pipelineId: filter.pipelineId, view: filter.view);
});

final dealProvider = FutureProvider.autoDispose.family<Deal, int>((ref, id) {
  ref.refreshOnPipelineWrite();
  return ref.watch(dealRepositoryProvider).get(id);
});

final dealScoreProvider = FutureProvider.autoDispose.family<DealScore, int>((
  ref,
  id,
) {
  ref.refreshOnPipelineWrite();
  return ref.watch(dealRepositoryProvider).score(id);
});

final dealPredictionProvider = FutureProvider.autoDispose
    .family<DealPrediction, int>((ref, id) {
      ref.refreshOnPipelineWrite();
      return ref.watch(dealRepositoryProvider).prediction(id);
    });

/// The newest entries; the activity screen pages through the rest.
final dealRecentActivityProvider = FutureProvider.autoDispose
    .family<PageResult<ActivityItem>, int>((ref, id) {
      ref.refreshOnPipelineWrite();
      return ref.watch(dealRepositoryProvider).activity(id, limit: 5);
    });

final clientRefProvider = FutureProvider.autoDispose.family<ClientRef, int>(
  (ref, id) => ref.watch(dealRepositoryProvider).client(id),
);
