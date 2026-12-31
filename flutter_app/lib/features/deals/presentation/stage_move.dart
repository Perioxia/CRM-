import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/features/deals/presentation/next_step_page.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/providers/deals_providers.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

/// Deals whose stage move is waiting for the server.
final movingDealsProvider = NotifierProvider<MovingDeals, Set<int>>(
  MovingDeals.new,
);

class MovingDeals extends Notifier<Set<int>> {
  @override
  Set<int> build() {
    ref.watch(dataScopeProvider);
    return const {};
  }

  void add(int id) => state = {...state, id};

  void remove(int id) => state = {...state}..remove(id);
}

/// The fields a blueprint may require before a deal leaves a stage.
const dealRequiredFields = {
  'title': 'Title',
  'amount': 'Amount',
  'expected_close': 'Expected Close',
  'client_id': 'Client',
  'probability': 'Probability',
};

/// Why the server refused a move, with the fields a blueprint still needs.
String moveRefusal(BuildContext context, Object error) {
  final reason = context.t(errorMessage(error));
  final data = error is DioException ? error.response?.data : null;
  final detail = data is Map ? data['detail'] : null;
  final missing = detail is Map ? detail['missing_fields'] : null;
  if (missing is! List || missing.isEmpty) return reason;
  final names = [
    for (final field in missing)
      context.t(dealRequiredFields[field] ?? '$field'),
  ];
  return '$reason: ${names.join(', ')}';
}

/// Asks for a stage and moves [deal] there. The deal stays where it is until the
/// server accepts, and a refusal is explained in a dialog.
Future<void> moveDealStage(
  BuildContext context,
  WidgetRef ref,
  Deal deal,
) async {
  final stage = await showModalBottomSheet<DealStage>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _StageSheet(deal: deal),
  );
  if (stage == null || !context.mounted) return;

  final repository = ref.read(dealRepositoryProvider);
  final moving = ref.read(movingDealsProvider.notifier);
  final revision = ref.read(pipelineRevisionProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  moving.add(deal.id);
  Object? refusal;
  try {
    await repository.moveStage(deal.id, stage.id);
  } catch (error) {
    refusal = error;
  }
  moving.remove(deal.id);
  revision.bump();
  if (!navigator.mounted) return;

  if (refusal == null) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            navigator.context.t('Moved to {stage}', {'stage': stage.name}),
          ),
        ),
      );
    return;
  }
  final schedule = await showDialog<bool>(
    context: navigator.context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(dialog.t('Deal not moved')),
      content: Text(moveRefusal(dialog, refusal!)),
      actions: [
        if (deal.missingNextActivity)
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(dialog.t('Schedule next step')),
          ),
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(dialog.t('OK')),
        ),
      ],
    ),
  );
  if (schedule == true && navigator.mounted) {
    await openPage<void>(navigator.context, NextStepPage(deal: deal));
  }
}

class _StageSheet extends ConsumerWidget {
  const _StageSheet({required this.deal});

  final Deal deal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = dealStagesProvider(deal.pipelineId);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                context.t('Move to stage'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Flexible(
              child: AsyncView<List<DealStage>>(
                value: ref.watch(provider),
                onRetry: () => ref.invalidate(provider),
                data: (stages) => ListView(
                  shrinkWrap: true,
                  children: [
                    for (final stage in stages)
                      if (stage.isActive || stage.id == deal.stageId)
                        ListTile(
                          title: Text(stage.name),
                          selected: stage.id == deal.stageId,
                          trailing: stage.id == deal.stageId
                              ? const Icon(Icons.check)
                              : null,
                          enabled: stage.id != deal.stageId,
                          onTap: () => Navigator.pop(context, stage),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
