import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/task.dart';
import 'package:perioxia_crm/data/repositories/task_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/tasks/providers/tasks_provider.dart';
import 'package:perioxia_crm/shared/sheets/create_task_sheet.dart';
import 'package:perioxia_crm/shared/sheets/manager_create_task_sheet.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/empty_state.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/scrollable_fill.dart';

enum TaskTab { all, overdue, today, upcoming, completed }

/// The web pages' grouping. A rep sees an undated task under Upcoming; the
/// manager's page shows it only under All.
bool taskBelongs(Task task, TaskTab tab, DateTime now, {bool manager = false}) {
  if (tab == TaskTab.completed) return task.isCompleted;
  if (task.isCompleted) return false;
  if (tab == TaskTab.all) return true;
  final due = task.due;
  if (due == null) return tab == TaskTab.upcoming && !manager;
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(due.year, due.month, due.day);
  return switch (tab) {
    TaskTab.overdue => day.isBefore(today),
    TaskTab.today => day == today,
    _ => day.isAfter(today),
  };
}

/// `Today`, `Tomorrow`, `3 days ago`, else the date; with the time when set.
String taskDueLabel(BuildContext context, DateTime due, DateTime now) {
  final days = DateTime.utc(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  final timed = due.hour != 0 || due.minute != 0;
  final day = switch (days) {
    0 => context.t('Today'),
    1 => context.t('Tomorrow'),
    -1 => context.t('1 day ago'),
    < 0 => context.t('{count} days ago', {'count': -days}),
    _ => formatDate(due),
  };
  if (!timed) return day;
  return '$day, ${TimeOfDay.fromDateTime(due).format(context)}';
}

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  TaskTab? _chosen;

  static const _labels = {
    TaskTab.all: 'All',
    TaskTab.overdue: 'Overdue',
    TaskTab.today: 'Today',
    TaskTab.upcoming: 'Upcoming',
    TaskTab.completed: 'Completed',
  };

  @override
  Widget build(BuildContext context) {
    final manager = appRoleOf(ref.watch(authProvider).user) == AppRole.manager;
    final tab = _chosen ?? (manager ? TaskTab.all : TaskTab.today);
    void reload() => ref.invalidate(tasksProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Tasks'))),
      floatingActionButton: FloatingActionButton(
        tooltip: context.t('New Task'),
        onPressed: () => showSheet(
          context,
          manager
              ? ManagerCreateTaskSheet(onCreated: reload)
              : CreateTaskSheet(onCreated: reload),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          const SizedBox(height: 4),
          ChipBar<TaskTab>(
            options: [
              for (final entry in _labels.entries)
                if (manager || entry.key != TaskTab.all)
                  (entry.key, entry.value),
            ],
            selected: tab,
            onSelected: (value) => setState(() => _chosen = value),
          ),
          Expanded(
            child: AsyncView<List<Task>>(
              value: ref.watch(tasksProvider),
              onRetry: reload,
              data: (tasks) {
                final now = DateTime.now();
                final shown = [
                  for (final task in tasks)
                    if (taskBelongs(task, tab, now, manager: manager)) task,
                ];
                final completed = tasks
                    .where((task) => task.isCompleted)
                    .length;
                final list = RefreshIndicator(
                  onRefresh: () async => reload(),
                  child: shown.isEmpty
                      ? ScrollableFill(
                          child: EmptyState(
                            icon: Icons.task_alt,
                            title: context.t('No tasks here.'),
                          ),
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                          itemCount: shown.length,
                          itemBuilder: (context, index) => _TaskCard(
                            key: ValueKey(shown[index].id),
                            task: shown[index],
                            overdue: taskBelongs(
                              shown[index],
                              TaskTab.overdue,
                              now,
                            ),
                          ),
                        ),
                );
                if (!manager) return list;
                return Column(
                  children: [
                    Expanded(child: list),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 96, 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: MutedText(
                          context.t('{count} tasks · Completion: {percent}%', {
                            'count': shown.length,
                            'percent': tasks.isEmpty
                                ? 0
                                : (completed * 100 / tasks.length).round(),
                          }),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskCard extends ConsumerWidget {
  const _TaskCard({super.key, required this.task, required this.overdue});

  final Task task;
  final bool overdue;

  Future<void> _openRecord(BuildContext context, WidgetRef ref) async {
    final router = GoRouter.of(context);
    await runWrite(context, () async {
      final record = await ref
          .read(taskRepositoryProvider)
          .getTaskRecord(task.id);
      if (record.leadId != null) {
        router.push('/leads/${record.leadId}');
      } else if (record.clientId != null) {
        router.push('/clients/${record.clientId}');
      } else {
        throw const ApiException(message: 'This record is no longer linked.');
      }
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = task.isCompleted;
    final due = task.due;
    final rep = appRoleOf(ref.watch(authProvider).user) == AppRole.sales;
    return RecordCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WriteBuilder(
            builder: (context, run) => IconButton(
              tooltip: context.t(
                done ? 'Mark as not done' : 'Mark as completed',
              ),
              icon: Icon(
                done ? Icons.check_circle : Icons.radio_button_unchecked,
                color: done ? context.desk.success : context.desk.textMuted,
              ),
              onPressed: run == null
                  ? null
                  : () {
                      final container = ProviderScope.containerOf(
                        context,
                        listen: false,
                      );
                      run(
                        () => container
                            .read(taskRepositoryProvider)
                            .setStatus(task.id, done ? 'Pending' : 'Completed'),
                        onSuccess: () => container.invalidate(tasksProvider),
                      );
                    },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (task.description != null && task.description!.isNotEmpty)
                  MutedText(task.description!),
                MutedText(
                  [
                    if (due == null)
                      context.t('No date')
                    else
                      taskDueLabel(context, due, DateTime.now()),
                    if (task.priority != null) context.t(task.priority!),
                    if (task.assignedByManager)
                      context.t('Assigned By Manager')
                    else if (rep)
                      context.t('Self Assigned'),
                  ].join(' · '),
                  color: overdue ? context.desk.error : null,
                ),
                if (task.hasRecord)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(48, 48),
                      alignment: Alignment.centerLeft,
                    ),
                    onPressed: () => _openRecord(context, ref),
                    icon: Icon(
                      task.entityType == 'Lead'
                          ? Icons.person_outline
                          : Icons.business_outlined,
                      size: 16,
                    ),
                    label: Text(task.entity ?? context.t(task.entityType!)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
