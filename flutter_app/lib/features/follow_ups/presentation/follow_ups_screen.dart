import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/follow_up.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/follow_ups/presentation/follow_up_forms.dart';
import 'package:perioxia_crm/features/follow_ups/providers/follow_ups_provider.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/empty_state.dart';
import 'package:perioxia_crm/shared/widgets/scrollable_fill.dart';

class FollowUpsScreen extends ConsumerWidget {
  const FollowUpsScreen({super.key});

  static const _sections = {
    FollowUpGroup.overdue: 'Overdue',
    FollowUpGroup.today: 'Today',
    FollowUpGroup.upcoming: 'Upcoming',
    FollowUpGroup.completed: 'Completed',
  };

  /// The rows under each heading, headings first. Completed ones run newest
  /// first.
  static List<Object> _rows(
    List<FollowUp> items,
    FollowUpFilter filter,
    DateTime now,
  ) {
    final groups = <FollowUpGroup, List<FollowUp>>{};
    for (final item in items) {
      groups.putIfAbsent(item.group(now), () => []).add(item);
    }
    return [
      for (final group in FollowUpGroup.values)
        if (groups[group] != null &&
            (filter == FollowUpFilter.all || filter.name == group.name)) ...[
          (group, groups[group]!.length),
          ...group == FollowUpGroup.completed
              ? groups[group]!.reversed
              : groups[group]!,
        ],
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(followUpFilterProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Follow-ups'))),
      floatingActionButton: FloatingActionButton(
        tooltip: context.t('New follow-up'),
        onPressed: () => showSheet(context, const CreateFollowUpSheet()),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          const SizedBox(height: 4),
          ChipBar<FollowUpFilter>(
            options: const [
              (FollowUpFilter.all, 'All'),
              (FollowUpFilter.today, 'Today'),
              (FollowUpFilter.overdue, 'Overdue'),
            ],
            selected: filter,
            onSelected: (value) =>
                ref.read(followUpFilterProvider.notifier).select(value),
          ),
          Expanded(
            child: AsyncView<List<FollowUp>>(
              value: ref.watch(followUpsProvider),
              onRetry: () => ref.invalidate(followUpsProvider),
              data: (items) {
                final now = DateTime.now();
                final rows = _rows(items, filter, now);
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(followUpsProvider),
                  child: rows.isEmpty
                      ? ScrollableFill(
                          child: EmptyState(
                            icon: Icons.event_available_outlined,
                            title: context.t('All clear'),
                            subtitle: context.t(
                              'No follow-ups need attention in this view.',
                            ),
                          ),
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                          itemCount: rows.length,
                          itemBuilder: (context, index) => switch (rows[index]) {
                            (final FollowUpGroup group, final int count) =>
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Text(
                                  '${context.t(_sections[group]!)} ($count)',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                            final FollowUp item => _FollowUpCard(
                              key: ValueKey(item.id),
                              item: item,
                              group: item.group(now),
                            ),
                            _ => const SizedBox.shrink(),
                          },
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FollowUpCard extends StatelessWidget {
  const _FollowUpCard({super.key, required this.item, required this.group});

  final FollowUp item;
  final FollowUpGroup group;

  int get _daysOverdue {
    final now = DateTime.now();
    final due = item.scheduledDate!;
    return DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(due.year, due.month, due.day)).inDays;
  }

  @override
  Widget build(BuildContext context) => RecordCard(
    onTap: () => context.push('/leads/${item.leadId}'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.leadName ?? '${context.t('Lead')} #${item.leadId}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if ([
              item.channel?.toUpperCase(),
              item.notes,
            ].whereType<String>().where((part) => part.isNotEmpty).join(' · ')
            case final text when text.isNotEmpty)
          Text(text),
        MutedText(
          [
            formatDate(item.scheduledDate),
            ?item.scheduledTime,
            if (group == FollowUpGroup.overdue)
              context.t('{count} days overdue', {'count': _daysOverdue}),
            if (!item.isPending) context.t(item.status),
          ].join(' · '),
          color: group == FollowUpGroup.overdue ? context.desk.error : null,
        ),
        if (item.isPending)
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => RescheduleDialog(item: item),
                  ),
                  child: Text(context.t('Reschedule')),
                ),
                OutlinedButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => CompleteFollowUpDialog(item: item),
                  ),
                  child: Text(context.t('Complete')),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
