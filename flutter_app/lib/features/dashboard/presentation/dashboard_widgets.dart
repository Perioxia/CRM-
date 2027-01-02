import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/dashboard/providers/dashboard_provider.dart';

typedef Stat = ({String label, String value, Color? color});

/// Figures two to a row.
class StatGrid extends StatelessWidget {
  const StatGrid(this.stats, {super.key, this.subtitles});

  /// Labels are English source strings; translated here.
  final List<Stat> stats;

  /// Optional English subtitle source strings keyed by [Stat.label].
  final Map<String, String>? subtitles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final stat in stats)
          SizedBox(
            width: (constraints.maxWidth - 8) / 2,
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MutedText(context.t(stat.label)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        stat.value,
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(color: stat.color),
                      ),
                    ),
                    if (subtitles?[stat.label] case final subtitle?)
                      MutedText(context.t(subtitle)),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

Color _sliceColor(BuildContext context, String label, int index) {
  switch (label.toLowerCase()) {
    case 'converted':
    case 'won':
    case 'client':
      return context.desk.success;
    case 'lost':
    case 'lost client':
      return context.desk.error;
    case 'stalled':
      return context.desk.warning;
    case 'active':
    case 'contacted':
    case 'proposal':
      return context.desk.accent;
    case 'new':
    case 'qualified':
      return context.desk.info;
    default:
      final palette = [
        context.desk.accent,
        context.desk.info,
        context.desk.success,
        context.desk.warning,
        context.desk.error,
      ];
      return palette[index % palette.length];
  }
}

/// Each slice as a share of [total].
class Breakdown extends StatelessWidget {
  const Breakdown({super.key, required this.slices, required this.total});

  final List<Slice> slices;
  final int total;

  @override
  Widget build(BuildContext context) {
    if (slices.isEmpty) return MutedText(context.t('No data yet'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, slice) in slices.indexed)
          Builder(
            builder: (context) {
              final tone = _sliceColor(context, slice.label, index);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: tone,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(child: Text(context.t(slice.label))),
                        Text(
                          '${slice.count} (${total > 0 ? (slice.count * 100 / total).round() : 0}%)',
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: total > 0 ? slice.count / total : 0,
                      color: tone,
                      backgroundColor: context.desk.border,
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

class PriorityTaskRow extends StatelessWidget {
  const PriorityTaskRow({super.key, required this.task, required this.onTap});

  final PriorityTask task;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = task.overdue ? context.desk.error : context.desk.warning;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              task.overdue ? Icons.warning_amber_rounded : Icons.schedule,
              color: color,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(task.title),
                  MutedText(
                    [
                      context.t(task.overdue ? 'Overdue' : 'Due today'),
                      task.dueDate == null
                          ? context.t('No due date')
                          : context.t('Due {date}', {
                              'date': formatDate(task.dueDate),
                            }),
                    ].join(' · '),
                    color: color,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
