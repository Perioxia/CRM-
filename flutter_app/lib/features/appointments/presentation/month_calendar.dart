import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/meeting_item.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.meetings,
    required this.selected,
    required this.onSelect,
    required this.onMonth,
  });

  /// The first day of the month shown.
  final DateTime month;
  final List<MeetingItem> meetings;
  final int? selected;
  final ValueChanged<int?> onSelect;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    final blanks = month.weekday - DateTime.monday;
    final counts = <int, int>{};
    for (final meeting in meetings) {
      final start = meeting.startsAt?.toLocal();
      if (start == null) continue;
      counts[start.day] = (counts[start.day] ?? 0) + 1;
    }
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: context.t('Previous month'),
              icon: const Icon(Icons.chevron_left),
              onPressed: () => onMonth(DateTime(month.year, month.month - 1)),
            ),
            Expanded(
              child: Text(
                MaterialLocalizations.of(context).formatMonthYear(month),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: context.t('Next month'),
              icon: const Icon(Icons.chevron_right),
              onPressed: () => onMonth(DateTime(month.year, month.month + 1)),
            ),
          ],
        ),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.3,
          children: [
            for (final name in _weekdays)
              Center(
                child: Text(
                  context.t(name),
                  style: TextStyle(fontSize: 11, color: context.desk.textMuted),
                ),
              ),
            for (var i = 0; i < blanks; i++) const SizedBox.shrink(),
            for (var day = 1; day <= days; day++)
              InkWell(
                onTap: () => onSelect(selected == day ? null : day),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: selected == day ? context.desk.accentSubtle : null,
                    border: Border.all(color: context.desk.border),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('$day', style: const TextStyle(fontSize: 12)),
                      if (counts[day] case final count?)
                        Text(
                          '●' * (count > 3 ? 3 : count),
                          style: TextStyle(
                            fontSize: 6,
                            color: context.desk.accent,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
