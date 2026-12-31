import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/features/imports/presentation/import_menu.dart';
import 'package:perioxia_crm/features/imports/presentation/csv_import_screen.dart';
import 'package:perioxia_crm/features/deals/presentation/stage_move.dart';
import 'package:perioxia_crm/features/deals/presentation/deal_config.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/features/deals/presentation/deal_card.dart';
import 'package:perioxia_crm/features/deals/presentation/deal_form_page.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/providers/deals_providers.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

const _views = {'': 'All', 'due_today': 'Due today', 'rotting': 'Rotting'};

String _emptyMessage(String view) => switch (view) {
  'due_today' => 'No deals due today.',
  'rotting' => 'No rotting deals.',
  _ => 'No deals yet',
};

class DealsScreen extends ConsumerStatefulWidget {
  const DealsScreen({super.key});

  @override
  ConsumerState<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends ConsumerState<DealsScreen> {
  bool _board = true;

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(dealFilterProvider);
    final role = appRoleOf(ref.watch(authProvider).user);
    final canConfigure = role == AppRole.admin || role == AppRole.md;
    final current = ref
        .watch(pipelinesProvider)
        .when(
          data: (pipelines) =>
              pipelines.where((p) => p.id == filter.pipelineId).firstOrNull ??
              (_board ? pipelines.where((p) => p.isDefault).firstOrNull : null),
          loading: () => null,
          error: (_, _) => null,
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Deals')),
        actions: [
          IconButton(
            tooltip: context.t(_board ? 'List view' : 'Board view'),
            icon: Icon(
              _board ? Icons.view_list_outlined : Icons.view_column_outlined,
            ),
            onPressed: () => setState(() => _board = !_board),
          ),
          ImportMenuButton(
            kind: ImportKind.deals,
            onChanged: () => ref.read(pipelineRevisionProvider.notifier).bump(),
            first: [
              (
                label: 'Saved views',
                onTap: () => showSheet(context, const SavedViewsSheet()),
              ),
              (label: 'Save view', onTap: () => saveCurrentView(context, ref)),
              if (canConfigure)
                (label: 'New pipeline', onTap: () => newPipeline(context)),
              if (canConfigure && current != null)
                (
                  label: current.blueprintEnabled
                      ? 'Stop enforcing blueprint'
                      : 'Enforce blueprint',
                  onTap: () => toggleBlueprint(context, current),
                ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: context.t('New Deal'),
        onPressed: () => openPage<void>(
          context,
          DealFormPage(pipelineId: filter.pipelineId),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          _Filters(board: _board),
          Expanded(
            child: _board
                ? const _Board()
                : _DealList(key: ValueKey(filter), filter: filter),
          ),
        ],
      ),
    );
  }
}

class _Filters extends ConsumerWidget {
  const _Filters({required this.board});

  final bool board;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(dealFilterProvider);
    final notifier = ref.read(dealFilterProvider.notifier);
    return ref
        .watch(pipelinesProvider)
        .when(
          loading: () => _row(context, filter, notifier, const []),
          error: (error, _) => Column(
            children: [
              _row(context, filter, notifier, const []),
              ErrorBanner(
                message: context.t(errorMessage(error)),
                onRetry: () => ref.invalidate(pipelinesProvider),
              ),
            ],
          ),
          data: (pipelines) => _row(context, filter, notifier, pipelines),
        );
  }

  Widget _row(
    BuildContext context,
    DealFilter filter,
    DealFilterNotifier notifier,
    List<Pipeline> pipelines,
  ) {
    final defaultPipeline = pipelines.where((p) => p.isDefault).firstOrNull;
    final selected = pipelines
        .where(
          (p) =>
              p.id ==
              (filter.pipelineId ?? (board ? defaultPipeline?.id : null)),
        )
        .firstOrNull;
    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          spacing: 8,
          children: [
            if (pipelines.length > 1)
              PopupMenuButton<int>(
                tooltip: context.t('Pipeline'),
                onSelected: (id) =>
                    notifier.selectPipeline(id == 0 ? null : id),
                itemBuilder: (context) => [
                  if (!board)
                    PopupMenuItem(
                      value: 0,
                      child: Text(context.t('All pipelines')),
                    ),
                  for (final pipeline in pipelines)
                    PopupMenuItem(
                      value: pipeline.id,
                      child: Text(pipeline.name),
                    ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.arrow_drop_down),
                  label: Text(selected?.name ?? context.t('All pipelines')),
                ),
              ),
            for (final view in _views.entries)
              ChoiceChip(
                label: Text(context.t(view.value)),
                selected: filter.view == view.key,
                onSelected: (_) => notifier.selectView(view.key),
              ),
          ],
        ),
      ),
    );
  }
}

class _Board extends ConsumerWidget {
  const _Board();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(dealFilterProvider).view;
    return AsyncView<DealBoard>(
      value: ref.watch(dealBoardProvider),
      onRetry: () => ref.invalidate(dealBoardProvider),
      isEmpty: (board) => board.stages.isEmpty,
      emptyTitle: 'This pipeline has no stages',
      data: (board) => DefaultTabController(
        key: ValueKey(
          '${board.pipelineId}:${board.stages.map((s) => s.id).join(',')}',
        ),
        length: board.stages.length,
        child: Column(
          children: [
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                for (final stage in board.stages)
                  Tab(text: '${stage.name} (${stage.deals.length})'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final stage in board.stages)
                    _StageColumn(board: board, stage: stage, view: view),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageColumn extends ConsumerWidget {
  const _StageColumn({
    required this.board,
    required this.stage,
    required this.view,
  });

  final DealBoard board;
  final BoardStage stage;
  final String view;

  /// Admin and md, on a pipeline that enforces a blueprint.
  bool _canEditRequired(WidgetRef ref) {
    final role = appRoleOf(ref.watch(authProvider).user);
    if (role != AppRole.admin && role != AppRole.md) return false;
    return ref
        .watch(pipelinesProvider)
        .when(
          data: (pipelines) => pipelines.any(
            (p) => p.id == board.pipelineId && p.blueprintEnabled,
          ),
          loading: () => false,
          error: (_, _) => false,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = TextStyle(fontSize: 13, color: context.desk.textSecondary);
    final anyDeals = board.stages.any((s) => s.deals.isNotEmpty);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(dealBoardProvider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
        children: [
          Text(
            '${context.t('Total')} ${formatInr(stage.total)} · '
            '${context.t('Weighted')} ${formatInr(stage.weighted)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Text(
            '${context.t('Open Forecast')} ${formatInr(board.openForecast)} · '
            '${context.t('Won')} ${formatInr(board.wonValue)}',
            style: muted,
          ),
          if (stage.requiredFields.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final field in stage.requiredFields)
                  Tag(
                    context.t(dealRequiredFields[field] ?? field),
                    context.desk.accent,
                  ),
              ],
            ),
          if (_canEditRequired(ref))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => RequiredFieldsDialog(stage: stage),
                ),
                icon: const Icon(Icons.rule, size: 18),
                label: Text(context.t('Required to leave')),
              ),
            ),
          const SizedBox(height: 8),
          if (stage.deals.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                context.t(
                  anyDeals ? 'No deals in this stage' : _emptyMessage(view),
                ),
                textAlign: TextAlign.center,
                style: muted,
              ),
            ),
          for (final deal in stage.deals)
            DealCard(
              key: ValueKey(deal.id),
              deal: deal,
              onTap: () => context.push('/deals/${deal.id}'),
            ),
        ],
      ),
    );
  }
}

class _DealList extends ConsumerStatefulWidget {
  const _DealList({super.key, required this.filter});

  final DealFilter filter;

  @override
  ConsumerState<_DealList> createState() => _DealListState();
}

class _DealListState extends ConsumerState<_DealList> {
  late final _list = PagedListController<Deal>(
    (skip, limit) => ref
        .read(dealRepositoryProvider)
        .list(
          skip: skip,
          limit: limit,
          pipelineId: widget.filter.pipelineId,
          view: widget.filter.view,
        ),
  );

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pipelineRevisionProvider, (_, _) => _list.refresh());
    return PagedListView<Deal>(
      controller: _list,
      emptyTitle: _emptyMessage(widget.filter.view),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
      itemBuilder: (context, deal) => DealCard(
        key: ValueKey(deal.id),
        deal: deal,
        showStage: true,
        onTap: () => context.push('/deals/${deal.id}'),
      ),
    );
  }
}
