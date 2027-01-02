import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/models/quote.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/custom_fields/custom_values_section.dart';
import 'package:perioxia_crm/features/deals/presentation/deal_activity_page.dart';
import 'package:perioxia_crm/features/deals/presentation/deal_extras.dart';
import 'package:perioxia_crm/features/deals/presentation/deal_form_page.dart';
import 'package:perioxia_crm/features/deals/presentation/next_step_page.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/presentation/stage_move.dart';
import 'package:perioxia_crm/features/deals/providers/deals_providers.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/features/quotes/presentation/quote_tile.dart';
import 'package:perioxia_crm/features/quotes/providers/quotes_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class DealDetailScreen extends ConsumerWidget {
  const DealDetailScreen({super.key, required this.dealId});

  final int dealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(context.t('Deal'))),
    body: AsyncView<Deal>(
      value: ref.watch(dealProvider(dealId)),
      onRetry: () => ref.invalidate(dealProvider(dealId)),
      data: (deal) => RefreshIndicator(
        onRefresh: () async =>
            ref.read(pipelineRevisionProvider.notifier).bump(),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            _Header(deal),
            if (deal.approvalPending || deal.approvalRejected) _Approval(deal),
            if (deal.stageType == 'open') _NextStep(deal),
            _Details(deal),
            CustomValuesSection(
              entity: 'deal',
              values: deal.customFields,
              canEdit: true,
              save: (context, values) async {
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                await container.read(dealRepositoryProvider).update(deal.id, {
                  'custom_fields': values,
                });
                container.read(pipelineRevisionProvider.notifier).bump();
              },
            ),
            _Quotes(deal),
            DealContact(dealId: deal.id),
            _Score(deal.id),
            _Prediction(deal.id),
            _Activity(deal.id),
          ],
        ),
      ),
    ),
  );
}

class _Header extends ConsumerWidget {
  const _Header(this.deal);

  final Deal deal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moving = ref.watch(movingDealsProvider).contains(deal.id);
    return Section(
      children: [
        Text(deal.title, style: Theme.of(context).textTheme.titleLarge),
        BigAmount(formatInr(deal.amount)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Tag(deal.stageName ?? '—', context.desk.info),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: moving
                  ? null
                  : () => moveDealStage(context, ref, deal),
              icon: moving
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.swap_horiz),
              label: Text(context.t('Move stage')),
            ),
            OutlinedButton.icon(
              onPressed: () =>
                  openPage<void>(context, DealFormPage(deal: deal)),
              icon: const Icon(Icons.edit_outlined),
              label: Text(context.t('Edit')),
            ),
          ],
        ),
      ],
    );
  }
}

class _Approval extends ConsumerWidget {
  const _Approval(this.deal);

  final Deal deal;

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run, {
    required bool approve,
  }) async {
    final confirmed = await confirmAction(
      context,
      title: approve ? 'Approve deal?' : 'Reject deal?',
      message: approve
          ? '{title} for {amount} can then be closed.'
          : '{title} for {amount} cannot be closed while rejected.',
      action: approve ? 'Approve' : 'Reject',
      args: {'title': deal.title, 'amount': formatInr(deal.amount)},
    );
    if (!confirmed || !context.mounted) return;
    final repository = ref.read(dealRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    await run(() async {
      await (approve ? repository.approve : repository.reject)(deal.id);
      revision.bump();
    }, success: approve ? 'Deal approved' : 'Deal rejected');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = appRoleOf(ref.watch(authProvider).user);
    final canApprove = role == AppRole.md || role == AppRole.admin;
    final String message;
    if (deal.approvalRejected) {
      message = 'Approval was rejected. The deal cannot be marked won or lost.';
    } else {
      message = canApprove
          ? 'This amount needs your approval before the deal can be closed.'
          : 'Waiting for admin or MD approval. The deal cannot be marked won or lost until then.';
    }
    return Section(
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ApprovalTag(deal.approvalStatus),
        ),
        const SizedBox(height: 8),
        Text(context.t(message)),
        if (deal.approvalPending && canApprove) ...[
          const SizedBox(height: 12),
          WriteBuilder(
            builder: (context, run) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: run == null
                      ? null
                      : () => _decide(context, ref, run, approve: true),
                  child: Text(context.t('Approve')),
                ),
                OutlinedButton(
                  onPressed: run == null
                      ? null
                      : () => _decide(context, ref, run, approve: false),
                  child: Text(context.t('Reject')),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _NextStep extends StatelessWidget {
  const _NextStep(this.deal);

  final Deal deal;

  @override
  Widget build(BuildContext context) {
    final next = deal.nextActivity;
    return Section(
      title: 'Next step',
      children: [
        if (next != null)
          Text('${next.title}\n${formatDateTime(next.at)}')
        else
          Text(
            context.t(
              'No upcoming task or meeting. Add one before moving the deal forward.',
            ),
            style: TextStyle(color: context.desk.warning),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: () => openPage<void>(context, NextStepPage(deal: deal)),
            icon: const Icon(Icons.add_task),
            label: Text(context.t('Schedule next step')),
          ),
        ),
      ],
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details(this.deal);

  final Deal deal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientId = deal.clientId;
    return Section(
      title: 'Details',
      children: [
        InfoRow(
          'Probability',
          deal.effectiveProbability == null
              ? '—'
              : '${deal.effectiveProbability}%',
        ),
        InfoRow(
          'Weighted value',
          deal.weightedValue == null ? '—' : formatInr(deal.weightedValue),
        ),
        InfoRow('Expected Close', formatDate(deal.expectedClose)),
        if (deal.closedAt != null)
          InfoRow('Closed on', formatDate(deal.closedAt)),
        InfoRow('Created', formatDate(deal.createdAt)),
        if (deal.source != null) InfoRow('Source', deal.source!),
        if (clientId != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              ref
                  .watch(clientRefProvider(clientId))
                  .when(
                    data: (client) => client.name,
                    loading: () => '…',
                    error: (_, _) =>
                        context.t('Client #{id}', {'id': clientId}),
                  ),
            ),
            subtitle: Text(context.t('Client')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/clients/$clientId'),
          )
        else
          InfoRow('Client', context.t('None')),
      ],
    );
  }
}

class _Quotes extends ConsumerWidget {
  const _Quotes(this.deal);

  final Deal deal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = (dealId: deal.id, clientId: null);
    return Section(
      title: 'Quotations',
      children: [
        AsyncView<List<Quote>>(
          value: ref.watch(quoteListProvider(scope)),
          onRetry: () => ref.invalidate(quoteListProvider(scope)),
          data: (quotes) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (quotes.isEmpty) Text(context.t('No quotes yet')),
              for (final quote in quotes) ...[
                QuoteTile(quote),
                QuoteShare(key: ValueKey(quote.id), quote: quote),
              ],
              if (quotes.isNotEmpty)
                TextButton(
                  onPressed: () => context.push('/quotes?deal_id=${deal.id}'),
                  child: Text(context.t('View all')),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (deal.clientId == null)
          Text(
            context.t('Add a client to this deal before creating a quotation.'),
            style: TextStyle(color: context.desk.warning),
          )
        else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => context.push(
                '/quotes/new?client_id=${deal.clientId}&deal_id=${deal.id}',
              ),
              icon: const Icon(Icons.add),
              label: Text(context.t('New quotation')),
            ),
          ),
      ],
    );
  }
}

const _operators = {
  'eq': '=',
  'ne': '≠',
  'gt': '>',
  'gte': '≥',
  'lt': '<',
  'lte': '≤',
};

Color _bandColor(BuildContext context, num fraction) {
  if (fraction >= 0.66) return context.desk.success;
  if (fraction >= 0.33) return context.desk.warning;
  return context.desk.textMuted;
}

class _ColoredValueRow extends StatelessWidget {
  const _ColoredValueRow(this.label, this.value, this.positive);

  final String label;
  final String value;
  final bool positive;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: context.desk.textSecondary),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            color: positive ? context.desk.success : context.desk.error,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _Score extends ConsumerWidget {
  const _Score(this.dealId);

  final int dealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Section(
    title: 'Score',
    children: [
      AsyncView<DealScore>(
        value: ref.watch(dealScoreProvider(dealId)),
        onRetry: () => ref.invalidate(dealScoreProvider(dealId)),
        data: (score) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Tag(
                '${score.score}',
                _bandColor(context, score.score / 100),
              ),
            ),
            const SizedBox(height: 6),
            if (!score.hasRules)
              Text(context.t('No scoring rules configured.'))
            else if (score.matched.isEmpty)
              Text(context.t('No rules matched.')),
            for (final rule in score.matched)
              _ColoredValueRow(
                '${rule.field.replaceAll('_', ' ')} '
                '${_operators[rule.operator] ?? rule.operator.replaceAll('_', ' ')} '
                '${rule.value ?? ''}',
                rule.points >= 0 ? '+${rule.points}' : '${rule.points}',
                rule.points >= 0,
              ),
          ],
        ),
      ),
    ],
  );
}

class _Prediction extends ConsumerWidget {
  const _Prediction(this.dealId);

  final int dealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Section(
    title: 'Win prediction',
    children: [
      AsyncView<DealPrediction>(
        value: ref.watch(dealPredictionProvider(dealId)),
        onRetry: () => ref.invalidate(dealPredictionProvider(dealId)),
        data: (prediction) {
          final pct = (prediction.probability * 100).round();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Tag('$pct%', _bandColor(context, prediction.probability)),
              ),
              const SizedBox(height: 6),
              if (prediction.isBaseline)
                Text(
                  context.t(
                    'Baseline estimate. No prediction model has been trained yet.',
                  ),
                )
              else if (prediction.factors.isEmpty)
                Text(context.t('No contributing factors.')),
              for (final factor in prediction.factors)
                _ColoredValueRow(
                  '${factor.feature.replaceAll('_', ' ')}: ${factor.value}',
                  factor.contribution >= 0
                      ? '+${factor.contribution}'
                      : '${factor.contribution}',
                  factor.contribution >= 0,
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _Activity extends ConsumerWidget {
  const _Activity(this.dealId);

  final int dealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Section(
    title: 'Activity',
    children: [
      AsyncView<PageResult<ActivityItem>>(
        value: ref.watch(dealRecentActivityProvider(dealId)),
        onRetry: () => ref.invalidate(dealRecentActivityProvider(dealId)),
        data: (page) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (page.items.isEmpty) Text(context.t('No activity yet.')),
            for (final item in page.items) ActivityTile(item),
            if ((page.total ?? 0) > page.items.length)
              TextButton(
                onPressed: () =>
                    openPage<void>(context, DealActivityPage(dealId: dealId)),
                child: Text(context.t('See all activity')),
              ),
          ],
        ),
      ),
    ],
  );
}
