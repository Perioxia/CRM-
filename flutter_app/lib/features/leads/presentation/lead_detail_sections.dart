import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/repositories/task_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/leads/lead_rules.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_detail_screen.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Shown only when there is another lead with the same email or phone.
class DuplicatesSection extends ConsumerWidget {
  const DuplicatesSection({super.key, required this.lead});

  final LeadDetail lead;

  Future<void> _merge(
    BuildContext context,
    WriteRunner run,
    DuplicateLead duplicate,
  ) async {
    final yes = await confirmAction(
      context,
      title: context.t('Merge duplicate'),
      message: context.t(
        'Merge {source} into {keep}? Notes and tasks move here; the other lead goes to Trash.',
        {'source': '${duplicate.name} (#${duplicate.id})', 'keep': lead.name},
      ),
      confirm: context.t('Merge'),
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    await run(
      () => changeLead(
        context,
        lead.id,
        (leads) => leads.merge(keepId: lead.id, sourceId: duplicate.id),
      ),
      success: 'Leads merged',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(leadDuplicatesProvider(lead.id))
      .when(
        loading: () => const SizedBox.shrink(),
        error: (error, _) => ErrorBanner(
          message: context.t(errorMessage(error)),
          onRetry: () => ref.invalidate(leadDuplicatesProvider(lead.id)),
        ),
        data: (duplicates) => duplicates.isEmpty
            ? const SizedBox.shrink()
            : SectionCard(
                title: 'Possible duplicates',
                child: WriteBuilder(
                  builder: (context, run) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final duplicate in duplicates) ...[
                        Text(duplicate.name),
                        MutedText(
                          [
                            duplicate.email,
                            duplicate.phone,
                          ].whereType<String>().join(' · '),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: run == null
                                ? null
                                : () => _merge(context, run, duplicate),
                            child: Text(context.t('Merge into this lead')),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
      );
}

class LeadTasksSection extends ConsumerWidget {
  const LeadTasksSection({super.key, required this.rules});

  final LeadRules rules;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = [
      for (final task in rules.lead.tasks)
        if (!task.isCompleted) task,
    ];
    return SectionCard(
      title: 'Pending Tasks',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (open.isEmpty)
            MutedText(context.t('No pending tasks'))
          else
            MutedText(context.t('{count} Open', {'count': open.length})),
          for (final task in open)
            Row(
              key: ValueKey(task.id),
              children: [
                if (rules.canWork)
                  WriteBuilder(
                    builder: (context, run) => IconButton(
                      tooltip: context.t('Mark as completed'),
                      icon: const Icon(Icons.radio_button_unchecked),
                      onPressed: run == null
                          ? null
                          : () => run(
                              () => changeLead(
                                context,
                                rules.lead.id,
                                (_) => ref
                                    .read(taskRepositoryProvider)
                                    .setStatus(task.id, 'Completed'),
                              ),
                              success: 'Task completed',
                            ),
                    ),
                  ),
                Expanded(
                  child: InkWell(
                    onTap: () => context.push('/tasks'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(task.title),
                          MutedText(
                            [
                              if (task.dueDate == null)
                                context.t('No date')
                              else
                                formatDate(task.dueDate),
                              if (task.priority != null)
                                context.t(task.priority!),
                            ].join(' · '),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class LeadNotesSection extends StatelessWidget {
  const LeadNotesSection({super.key, required this.rules});

  final LeadRules rules;

  @override
  Widget build(BuildContext context) {
    final lead = rules.lead;
    final initial = lead.initialNote;
    final hasInitial = initial != null && initial.isNotEmpty;
    Widget note(String content, String byline) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.desk.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(content), MutedText(byline)],
      ),
    );
    return SectionCard(
      title: 'Recent Notes',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasInitial)
            note(initial, context.t('Added when the lead came in')),
          for (final entry in lead.notes)
            note(
              entry.content,
              '${entry.author ?? context.t('System')} · ${formatDateTime(entry.createdAt)}',
            ),
          if (!hasInitial && lead.notes.isEmpty)
            MutedText(context.t('No notes yet.')),
        ],
      ),
    );
  }
}

class LeadTagsSection extends StatefulWidget {
  const LeadTagsSection({super.key, required this.lead});

  final LeadDetail lead;

  @override
  State<LeadTagsSection> createState() => _LeadTagsSectionState();
}

class _LeadTagsSectionState extends State<LeadTagsSection> {
  final _tag = TextEditingController();

  @override
  void dispose() {
    _tag.dispose();
    super.dispose();
  }

  Future<void> _save(
    BuildContext context,
    WriteRunner run,
    List<String> tags, {
    VoidCallback? onSuccess,
  }) => run(
    () => changeLead(
      context,
      widget.lead.id,
      (leads) => leads.updateLead(widget.lead.id, {'tags': tags}),
    ),
    onSuccess: onSuccess,
  );

  @override
  Widget build(BuildContext context) {
    final tags = widget.lead.tags;
    return SectionCard(
      title: 'Tags',
      child: WriteBuilder(
        builder: (context, run) {
          void add() {
            final name = _tag.text.trim().toLowerCase();
            if (run == null || name.isEmpty) return;
            if (tags.contains(name)) return _tag.clear();
            _save(context, run, [...tags, name], onSuccess: _tag.clear);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tags.isEmpty) MutedText(context.t('No tags yet.')),
              Wrap(
                spacing: 8,
                children: [
                  for (final name in tags)
                    InputChip(
                      label: Text(name),
                      deleteButtonTooltipMessage: context.t('Remove'),
                      onDeleted: run == null
                          ? null
                          : () => _save(context, run, [
                              for (final other in tags)
                                if (other != name) other,
                            ]),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tag,
                      maxLength: 40,
                      onSubmitted: (_) => add(),
                      decoration: InputDecoration(
                        labelText: context.t('Add tag'),
                        counterText: '',
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.t('Add tag'),
                    icon: const Icon(Icons.add),
                    onPressed: run == null ? null : add,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class ScoreBadge extends StatelessWidget {
  const ScoreBadge({super.key, required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final color = score >= 70
        ? context.desk.success
        : score >= 40
        ? context.desk.warning
        : context.desk.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.track_changes, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            '${context.t('Score')} $score',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class LeadScoreSection extends StatelessWidget {
  const LeadScoreSection({super.key, required this.leadId});

  final int leadId;

  static const _operators = {
    'eq': '=',
    'ne': '≠',
    'in': 'in',
    'gt': '>',
    'gte': '≥',
    'lt': '<',
    'lte': '≤',
    'is_set': 'is set',
    'is_empty': 'is empty',
  };

  @override
  Widget build(BuildContext context) => ExpandCard(
    title: 'Score breakdown',
    child: Consumer(
      builder: (context, ref, _) => AsyncView<LeadScore>(
        value: ref.watch(leadScoreProvider(leadId)),
        onRetry: () => ref.invalidate(leadScoreProvider(leadId)),
        data: (score) {
          final matched = [
            for (final rule in score.breakdown)
              if (rule.matched) rule,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ScoreBadge(score: score.score),
              ),
              const SizedBox(height: 6),
              if (score.breakdown.isEmpty)
                MutedText(context.t('No scoring rules configured.'))
              else if (matched.isEmpty)
                MutedText(context.t('No rules matched.')),
              for (final rule in matched)
                Row(
                  children: [
                    Expanded(
                      child: MutedText(
                        [
                          rule.field,
                          context.t(_operators[rule.operator] ?? rule.operator),
                          ?rule.value,
                        ].join(' '),
                      ),
                    ),
                    Text(
                      rule.points >= 0 ? '+${rule.points}' : '${rule.points}',
                      style: TextStyle(
                        color: rule.points < 0
                            ? context.desk.error
                            : context.desk.success,
                      ),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    ),
  );
}
